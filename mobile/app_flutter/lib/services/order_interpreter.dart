import '../models/ocr_models.dart';
import '../utils/brazilian_number_parser.dart';
import 'ocr_reconstruction_service.dart';

class OrderInterpreter {
  const OrderInterpreter();

  ExtractedOrder interpret(
    OcrResult result, {
    DocumentStyle documentStyle = DocumentStyle.unknown,
  }) {
    final lines = result.blocks.expand((block) => block.lines).toList();
    final products = _extractProducts(result.blocks);
    final warnings = <String>[];

    if (products.isEmpty &&
        RegExp(
          r'\b(produto|produtos|item|itens|modelo|quantidade)\b',
        ).hasMatch(normalizeOcrText(result.text))) {
      warnings.add(
        'Se detectaron indicios de productos, pero no se pudo leer la tabla con seguridad. '
        'Revisa y completa los productos manualmente.',
      );
    }
    if (result.status == OcrStatus.illegible) {
      warnings.add(
        'No se reconoció texto legible. Intenta otra foto o completa los datos manualmente.',
      );
    }
    if (products.any((product) => product.possibleSubtotalMismatch)) {
      warnings.add(
        'Uno o más subtotales de producto no coinciden con la cantidad y el precio reconocidos.',
      );
    }

    final order = ExtractedOrder(
      company: _textField(
        _findCandidate(lines, r'empresa|razao social|nome fantasia|company'),
      ),
      orderNumber: _textField(
        _findCandidate(
          lines,
          r'n(?:umero|o)\s*(?:da\s*)?ordem|ordem\s*(?:n(?:umero|o)?\s*)?|ordem\s+de\s+servico|os|order\s*(?:number|no)',
        ),
      ),
      purchaseOrderNumber: _textField(
        _findCandidate(lines, r'n(?:umero|o)\s+do\s+pedido|pedido'),
      ),
      issueDate: _dateField(
        _findCandidate(
          lines,
          r'data\s+de\s+emissao|emissao|data\s+de\s+abertura|issue\s+date|order\s+date',
        ),
      ),
      deliveryDate: _dateField(
        _findCandidate(
          lines,
          r'data\s+de\s+entrega|previsao\s+de\s+entrega|entrega|delivery\s+date',
        ),
      ),
      client: ExtractedClient(
        name: _textField(
          _findCandidate(
            lines,
            r'nome\s+do\s+cliente|cliente|contratante|customer',
          ),
        ),
        document: _textField(
          _findCandidate(lines, r'cpf\s*/?\s*cnpj|cpf|cnpj|documento|document'),
        ),
        phone: _textField(
          _findCandidate(lines, r'telefone|fone|celular|whatsapp|phone'),
        ),
        address: _textField(_findCandidate(lines, r'endereco|address|morada')),
        city: _textField(_findCandidate(lines, r'cidade|municipio|city')),
      ),
      products: products,
      subtotal: _moneyField(
        _findCandidate(
          lines,
          r'subtotal(?:\s+geral)?|valor\s+dos\s+produtos|total\s+bruto',
        ),
      ),
      discount: _moneyField(
        _findCandidate(lines, r'desconto|abatimento|discount'),
      ),
      netTotal: _moneyField(
        _findCandidate(
          lines,
          r'total\s+liquido|valor\s+liquido|total\s+a\s+pagar|valor\s+final|total\s+final',
        ),
      ),
      observations: _textField(
        _findCandidate(lines, r'observacoes?|observacao|observations?|notas?'),
      ),
      materials: _textField(_findCandidate(lines, r'materiais?|materials?')),
      accessories: _textField(
        _findCandidate(lines, r'avios|aviamentos?|accessories'),
      ),
      documentStyle: documentStyle,
      warnings: List.unmodifiable(warnings),
    );

    final reconstructed = const OcrReconstructionService().reconstruct(
      order,
      result,
    );
    return documentStyle == DocumentStyle.digitalOrPrinted
        ? reconstructed
        : reconstructed.withDocumentStyle(documentStyle);
  }

  List<ExtractedProduct> _extractProducts(List<OcrBlock> blocks) {
    final products = <ExtractedProduct>[];
    final lines = blocks.expand((block) => block.lines).toList()
      ..sort((first, second) {
        final verticalOrder = first.boundingBox.top.compareTo(
          second.boundingBox.top,
        );
        return verticalOrder != 0
            ? verticalOrder
            : first.boundingBox.left.compareTo(second.boundingBox.left);
      });

    for (var index = 0; index < lines.length; index++) {
      final columns = _headerColumns(lines[index]);
      if (columns == null) continue;

      for (final line in lines.skip(index + 1)) {
        if (_headerColumns(line) != null || _endsProductTable(line.text)) {
          break;
        }
        final cells = _readCells(line, columns);
        final quantity = _quantityField(cells['quantity'], line.confidence);
        final description = _tableTextField(
          cells['description'],
          line.confidence,
        );
        if (quantity.value == null ||
            (description.value == null && cells['model'] == null)) {
          continue;
        }

        final unitPrice = _tableMoneyField(cells['unitPrice'], line.confidence);
        final subtotal = _tableMoneyField(cells['subtotal'], line.confidence);
        products.add(
          ExtractedProduct(
            code: _tableTextField(cells['code'], line.confidence),
            description: description,
            model: _tableTextField(cells['model'], line.confidence),
            size: _tableTextField(cells['size'], line.confidence),
            color: _tableTextField(cells['color'], line.confidence),
            unit: _tableTextField(cells['unit'], line.confidence),
            quantity: quantity,
            unitPrice: unitPrice,
            subtotal: subtotal,
            possibleSubtotalMismatch:
                quantity.status == RecognitionStatus.recognized &&
                unitPrice.status == RecognitionStatus.recognized &&
                subtotal.status == RecognitionStatus.recognized &&
                _hasSubtotalMismatch(
                  quantity.value,
                  unitPrice.value,
                  subtotal.value,
                ),
          ),
        );
      }
    }
    return List.unmodifiable(products);
  }

  bool _endsProductTable(String text) => RegExp(
    r'^(subtotal|desconto|total\s+liquido|observacoes?|materiais?)\b',
  ).hasMatch(normalizeOcrText(text));

  Map<String, double>? _headerColumns(OcrLine header) {
    final columns = <String, double>{};
    final elements = header.elements;
    for (var index = 0; index < elements.length; index++) {
      final text = _cleanHeader(elements[index].text);
      final next = index + 1 < elements.length
          ? _cleanHeader(elements[index + 1].text)
          : '';
      final previous = index > 0 ? _cleanHeader(elements[index - 1].text) : '';
      final center = _centerX(elements[index].boundingBox);

      if (text == 'codigo' || text == 'cod' || text == 'code') {
        columns['code'] = center;
      } else if (text == 'descricao' ||
          text == 'descripcion' ||
          text == 'produto' ||
          text == 'item' ||
          text == 'description') {
        columns['description'] = center;
      } else if (text == 'modelo' || text == 'model') {
        columns['model'] = center;
      } else if (text == 'tamanho' ||
          text == 'tam' ||
          text == 'talla' ||
          text == 'size') {
        columns['size'] = center;
      } else if (text == 'cor' || text == 'color') {
        columns['color'] = center;
      } else if (text == 'unidade' || text == 'un') {
        columns['unit'] = center;
      } else if (text == 'quantidade' ||
          text == 'qtd' ||
          text == 'qtde' ||
          text == 'cantidad' ||
          text == 'quantity') {
        columns['quantity'] = center;
      } else if (RegExp(r'^(preco|precio|valor)\s+unitario$').hasMatch(text)) {
        columns['unitPrice'] = center;
      } else if ((text == 'preco' || text == 'precio' || text == 'valor') &&
          next == 'unitario') {
        columns['unitPrice'] =
            (center + _centerX(elements[index + 1].boundingBox)) / 2;
      } else if (text == 'unitario' &&
          (previous == 'preco' ||
              previous == 'precio' ||
              previous == 'valor')) {
        columns['unitPrice'] =
            (center + _centerX(elements[index - 1].boundingBox)) / 2;
      } else if (text == 'subtotal' ||
          text == 'total' ||
          text == 'valor total') {
        columns['subtotal'] = center;
      } else if (text == 'valor' && next == 'total') {
        columns['subtotal'] =
            (center + _centerX(elements[index + 1].boundingBox)) / 2;
      }
    }

    final hasDescription = columns.containsKey('description');
    final hasQuantity = columns.containsKey('quantity');
    final hasPrice =
        columns.containsKey('unitPrice') || columns.containsKey('subtotal');
    return hasDescription && hasQuantity && hasPrice ? columns : null;
  }

  Map<String, String> _readCells(OcrLine line, Map<String, double> columns) {
    final sorted = columns.entries.toList()
      ..sort((first, second) => first.value.compareTo(second.value));
    final cells = <String, List<String>>{};

    for (final element in line.elements) {
      final x = _centerX(element.boundingBox);
      for (var index = 0; index < sorted.length; index++) {
        final left = index == 0
            ? double.negativeInfinity
            : (sorted[index - 1].value + sorted[index].value) / 2;
        final right = index == sorted.length - 1
            ? double.infinity
            : (sorted[index].value + sorted[index + 1].value) / 2;
        if (x >= left && x <= right) {
          cells.putIfAbsent(sorted[index].key, () => []).add(element.text);
          break;
        }
      }
    }

    return {
      for (final entry in cells.entries)
        entry.key: entry.value.join(' ').trim(),
    };
  }

  String _cleanHeader(String value) =>
      normalizeOcrText(value).replaceAll(RegExp(r'[^a-z0-9\s]'), ' ');

  double _centerX(OcrRect rect) => rect.left + rect.width / 2;

  _Candidate? _findCandidate(List<OcrLine> lines, String labelPattern) {
    final label = RegExp(
      '^(?:$labelPattern)\\s*(?::|#|-)?\\s*(.*?)\$',
      caseSensitive: false,
    );
    for (final line in lines) {
      final match = label.firstMatch(normalizeOcrText(line.text));
      final value = match?.group(1)?.trim();
      if (match == null || value == null || value.isEmpty) continue;
      final rawLine = line.text.trim();
      final rawValue = rawLine.length >= value.length
          ? rawLine.substring(rawLine.length - value.length).trim()
          : value;
      return _Candidate(rawValue, line.confidence);
    }
    return null;
  }

  ExtractedField<String> _textField(_Candidate? candidate) {
    if (candidate == null) return ExtractedField.notFound();
    final value = candidate.value.trim();
    if (value.isEmpty) return ExtractedField.notFound();
    return ExtractedField.recognized(
      value,
      confidence: candidate.confidence,
      requiresReview: _needsReview(candidate.confidence),
    );
  }

  ExtractedField<String> _dateField(_Candidate? candidate) {
    if (candidate == null) return ExtractedField.notFound();
    final rawDate = RegExp(
      r'\d{1,4}[./-]\d{1,2}[./-]\d{1,4}',
    ).firstMatch(candidate.value)?.group(0);
    final normalized = rawDate == null
        ? null
        : BrazilianDateParser.normalize(rawDate);
    if (normalized == null) {
      return ExtractedField.uncertain(
        candidate.value,
        confidence: candidate.confidence,
      );
    }
    return ExtractedField.recognized(
      normalized,
      confidence: candidate.confidence,
      requiresReview: _needsReview(candidate.confidence),
    );
  }

  ExtractedField<String> _moneyField(_Candidate? candidate) {
    if (candidate == null) return ExtractedField.notFound();
    final parsed = BrazilianNumberParser.parseMoney(candidate.value);
    if (parsed == null) {
      return ExtractedField.uncertain(
        candidate.value,
        confidence: candidate.confidence,
      );
    }
    if (parsed.isAmbiguous) {
      return ExtractedField.uncertain(
        parsed.value,
        confidence: candidate.confidence,
      );
    }
    return ExtractedField.recognized(
      parsed.value,
      confidence: candidate.confidence,
      requiresReview: _needsReview(candidate.confidence),
    );
  }

  ExtractedField<String> _tableTextField(String? value, double? confidence) {
    final text = value?.trim();
    if (text == null || text.isEmpty) return ExtractedField.notFound();
    return ExtractedField.recognized(
      text,
      confidence: confidence,
      requiresReview: true,
    );
  }

  ExtractedField<String> _quantityField(String? value, double? confidence) {
    if (value == null || value.trim().isEmpty) return ExtractedField.notFound();
    final parsed = BrazilianNumberParser.parseQuantity(value);
    if (parsed == null) {
      return ExtractedField.uncertain(value, confidence: confidence);
    }
    if (parsed.isAmbiguous) {
      return ExtractedField.uncertain(parsed.value, confidence: confidence);
    }
    return ExtractedField.recognized(
      parsed.value,
      confidence: confidence,
      requiresReview: _needsReview(confidence),
    );
  }

  ExtractedField<String> _tableMoneyField(String? value, double? confidence) {
    if (value == null || value.trim().isEmpty) return ExtractedField.notFound();
    final parsed = BrazilianNumberParser.parseMoney(value);
    if (parsed == null) {
      return ExtractedField.uncertain(value, confidence: confidence);
    }
    if (parsed.isAmbiguous) {
      return ExtractedField.uncertain(parsed.value, confidence: confidence);
    }
    return ExtractedField.recognized(
      parsed.value,
      confidence: confidence,
      requiresReview: true,
    );
  }

  bool _needsReview(double? confidence) =>
      confidence == null || confidence < 0.75;

  bool _hasSubtotalMismatch(
    String? quantity,
    String? unitPrice,
    String? subtotal,
  ) {
    if (quantity == null || unitPrice == null || subtotal == null) return false;
    final quantityThousandths = _scaledInteger(quantity, 3);
    final priceCents = _scaledInteger(unitPrice, 2);
    final subtotalCents = _scaledInteger(subtotal, 2);
    if (quantityThousandths == null ||
        priceCents == null ||
        subtotalCents == null ||
        quantityThousandths < BigInt.zero ||
        priceCents < BigInt.zero ||
        subtotalCents < BigInt.zero) {
      return false;
    }

    final expectedCents =
        (quantityThousandths * priceCents + BigInt.from(500)) ~/
        BigInt.from(1000);
    return expectedCents != subtotalCents;
  }

  BigInt? _scaledInteger(String value, int scale) {
    final negative = value.startsWith('-');
    final unsigned = value.replaceFirst(RegExp(r'^[+-]'), '');
    final parts = unsigned.split('.');
    if (parts.length > 2 || parts.first.isEmpty) return null;
    final fraction = parts.length == 1 ? '' : parts[1];
    if (fraction.length > scale ||
        !RegExp(r'^\d+$').hasMatch(parts.first) ||
        (fraction.isNotEmpty && !RegExp(r'^\d+$').hasMatch(fraction))) {
      return null;
    }
    final digits = '${parts.first}${fraction.padRight(scale, '0')}';
    final scaled = BigInt.tryParse(digits);
    if (scaled == null) return null;
    return negative ? -scaled : scaled;
  }
}

class _Candidate {
  const _Candidate(this.value, this.confidence);

  final String value;
  final double? confidence;
}
