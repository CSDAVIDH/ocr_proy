import '../models/ocr_models.dart';
import '../utils/brazilian_number_parser.dart';

class OrderReviewValidation {
  const OrderReviewValidation({required this.errors, required this.warnings});

  final List<String> errors;
  final List<String> warnings;

  bool get canConfirm => errors.isEmpty;
}

class ReviewedOrder {
  const ReviewedOrder({
    required this.order,
    required this.ocrResult,
    required this.originalImagePath,
    required this.confirmedAt,
    required this.warnings,
  });

  final ExtractedOrder order;
  final OcrResult ocrResult;
  final String? originalImagePath;
  final DateTime confirmedAt;
  final List<String> warnings;
}

class OrderReviewService {
  const OrderReviewService();

  static const serviceObservationsMaxLength = 2000;

  ExtractedOrder updateServiceObservations(ExtractedOrder order, String value) {
    final limitedValue = String.fromCharCodes(
      value.runes.take(serviceObservationsMaxLength),
    );
    return order.copyWith(serviceObservations: limitedValue);
  }

  ExtractedOrder addProduct(ExtractedOrder order) => _recalculateTotals(
    order.copyWith(products: [...order.products, _emptyProduct()]),
  );

  ExtractedOrder duplicateProduct(ExtractedOrder order, int index) {
    if (index < 0 || index >= order.products.length) return order;
    final products = [...order.products];
    products.insert(index + 1, products[index].copyWith());
    return _recalculateTotals(order.copyWith(products: products));
  }

  ExtractedOrder removeProduct(ExtractedOrder order, int index) {
    if (index < 0 || index >= order.products.length) return order;
    final products = [...order.products]..removeAt(index);
    return _recalculateTotals(order.copyWith(products: products));
  }

  ExtractedOrder updateProductServiceObservations(
    ExtractedOrder order,
    int index,
    String value,
  ) {
    if (index < 0 || index >= order.products.length) return order;
    final products = [...order.products];
    products[index] = products[index].copyWith(serviceObservations: value);
    return order.copyWith(products: products);
  }

  ExtractedOrder updateField(ExtractedOrder order, String label, String value) {
    final updated = order.withManualField(label, value);
    return label == 'Descuento' ? _recalculateNetTotal(updated) : updated;
  }

  ExtractedOrder updateProductField(
    ExtractedOrder order,
    int index,
    String label,
    String value,
  ) {
    if (index < 0 || index >= order.products.length) return order;
    final products = [...order.products];
    var product = products[index].withManualField(label, value);
    if (label == 'Cantidad' || label == 'Precio unitario') {
      product = _recalculateProduct(product);
    }
    products[index] = product;
    final warnings = [...order.warnings];
    if (!products.any((item) => item.possibleSubtotalMismatch)) {
      warnings.removeWhere(
        (warning) => warning.startsWith('Uno o más subtotales'),
      );
    }
    return _recalculateTotals(
      order.copyWith(products: products, warnings: warnings),
    );
  }

  OrderReviewValidation validate(ExtractedOrder order) {
    final errors = <String>[];
    final warnings = <String>[];
    _validateDate(order.issueDate, 'Data de emissão', errors);
    _validateDate(order.deliveryDate, 'Data de entrega', errors);

    for (var index = 0; index < order.products.length; index++) {
      final product = order.products[index];
      final label = 'Produto ${index + 1}';
      final quantityText = product.quantity.value?.trim() ?? '';
      final priceText = product.unitPrice.value?.trim() ?? '';
      final quantity = _quantityMilli(quantityText);
      final price = _moneyCents(priceText);

      if (quantityText.isNotEmpty &&
          (quantity == null || quantity <= BigInt.zero)) {
        errors.add('$label: a quantidade deve ser maior que zero.');
      }
      if (priceText.isNotEmpty && (price == null || price < BigInt.zero)) {
        errors.add('$label: o preço unitário deve ser válido e não negativo.');
      }
      if (quantityText.isEmpty || priceText.isEmpty) {
        warnings.add(
          '$label: quantidade ou preço ausente; os totais podem estar incompletos.',
        );
      }

      final subtotal = _moneyCents(product.subtotal.value ?? '');
      if (product.subtotal.value?.trim().isNotEmpty == true &&
          (subtotal == null || subtotal < BigInt.zero)) {
        errors.add('$label: o subtotal deve ser válido e não negativo.');
      }
      if (quantity != null &&
          price != null &&
          subtotal != null &&
          _subtotalCents(quantity, price) != subtotal) {
        warnings.add(
          '$label: subtotal diferente da quantidade multiplicada pelo preço.',
        );
      }
      if (product.possibleSubtotalMismatch) {
        warnings.add(
          '$label: o OCR detectou uma possível diferença de subtotal.',
        );
      }
    }

    final total = _moneyCents(order.subtotal.value ?? '');
    final discount = _moneyCents(order.discount.value ?? '');
    final net = _moneyCents(order.netTotal.value ?? '');
    if (order.discount.value?.trim().isNotEmpty == true &&
        (discount == null || discount < BigInt.zero)) {
      errors.add('O desconto deve ser válido e não negativo.');
    }
    if (order.subtotal.value?.trim().isNotEmpty == true &&
        (total == null || total < BigInt.zero)) {
      errors.add('O subtotal geral deve ser válido e não negativo.');
    }
    if (order.netTotal.value?.trim().isNotEmpty == true &&
        (net == null || net < BigInt.zero)) {
      errors.add('O total líquido deve ser válido e não negativo.');
    }
    if (total != null && discount != null && net != null) {
      if (total - discount != net) {
        warnings.add(
          'Os totais da ordem não coincidem com o subtotal menos o desconto.',
        );
      }
    } else if (total != null && discount != null && discount > total) {
      warnings.add('O desconto supera o subtotal geral.');
    }

    final itemTotals = _sumProductSubtotals(order.products);
    if (itemTotals != null && total != null && itemTotals != total) {
      warnings.add(
        'O subtotal geral não coincide com a soma dos subtotais dos produtos.',
      );
    }
    if (order.totalPieceQuantity?.value?.trim().isNotEmpty == true) {
      final printedQuantity = _quantityMilli(
        order.totalPieceQuantity!.value!,
      );
      final calculatedQuantity = _sumProductQuantities(order.products);
      if (printedQuantity != null &&
          calculatedQuantity != null &&
          printedQuantity != calculatedQuantity) {
        warnings.add(
          'A quantidade total impressa não coincide com a soma das peças dos produtos.',
        );
      }
    }

    return OrderReviewValidation(
      errors: List.unmodifiable(errors),
      warnings: List.unmodifiable(warnings.toSet()),
    );
  }

  ReviewedOrder? confirm({
    required ExtractedOrder order,
    required OcrResult ocrResult,
    required String? originalImagePath,
    DateTime? confirmedAt,
  }) {
    final validation = validate(order);
    if (!validation.canConfirm) return null;
    return ReviewedOrder(
      order: order.copyWith(
        products: List.unmodifiable(order.products),
        warnings: List.unmodifiable([
          ...order.warnings,
          ...validation.warnings,
        ]),
      ),
      ocrResult: ocrResult,
      originalImagePath: originalImagePath,
      confirmedAt: confirmedAt ?? DateTime.now(),
      warnings: validation.warnings,
    );
  }

  ExtractedProduct _recalculateProduct(ExtractedProduct product) {
    final quantity = _quantityMilli(product.quantity.value ?? '');
    final price = _moneyCents(product.unitPrice.value ?? '');
    if (quantity == null ||
        quantity <= BigInt.zero ||
        price == null ||
        price < BigInt.zero) {
      return product.copyWith(
        subtotal: ExtractedField<String>.calculated(null),
        possibleSubtotalMismatch: false,
      );
    }
    return product.copyWith(
      subtotal: ExtractedField<String>.calculated(
        _formatCents(_subtotalCents(quantity, price)),
      ),
      possibleSubtotalMismatch: false,
    );
  }

  ExtractedOrder _recalculateTotals(ExtractedOrder order) {
    final subtotal = _sumProductSubtotals(order.products);
    if (subtotal == null) {
      return order.copyWith(
        subtotal: _invalidateCalculatedField(order.subtotal),
        netTotal: _invalidateCalculatedField(order.netTotal),
      );
    }
    final discountText = order.discount.value?.trim() ?? '';
    final discount = _moneyCents(discountText);
    final updatedSubtotal = ExtractedField<String>.calculated(
      _formatCents(subtotal),
    );
    if (discount == null || discount < BigInt.zero || discount > subtotal) {
      return order.copyWith(
        subtotal: updatedSubtotal,
        netTotal: ExtractedField<String>.calculated(null),
      );
    }
    return order.copyWith(
      subtotal: updatedSubtotal,
      netTotal: ExtractedField<String>.calculated(
        _formatCents(subtotal - discount),
      ),
    );
  }

  ExtractedOrder _recalculateNetTotal(ExtractedOrder order) {
    final subtotal = _moneyCents(order.subtotal.value ?? '');
    final discount = _moneyCents(order.discount.value ?? '');
    if (subtotal == null ||
        discount == null ||
        subtotal < BigInt.zero ||
        discount < BigInt.zero ||
        discount > subtotal) {
      return order.copyWith(
        netTotal: _invalidateCalculatedField(order.netTotal),
      );
    }
    return order.copyWith(
      netTotal: ExtractedField<String>.calculated(
        _formatCents(subtotal - discount),
      ),
    );
  }

  ExtractedField<String> _invalidateCalculatedField(
    ExtractedField<String> field,
  ) => field.source == ExtractedValueSource.calculated
      ? ExtractedField<String>.calculated(null)
      : field.withReview(true);

  void _validateDate(
    ExtractedField<String> field,
    String label,
    List<String> errors,
  ) {
    final value = field.value?.trim() ?? '';
    if (value.isNotEmpty && BrazilianDateParser.normalize(value) == null) {
      errors.add('$label: informe uma data válida (dd/mm/aaaa).');
    }
  }

  BigInt? _sumProductSubtotals(List<ExtractedProduct> products) {
    if (products.isEmpty) return null;
    var total = BigInt.zero;
    for (final product in products) {
      final subtotal = _moneyCents(product.subtotal.value ?? '');
      if (subtotal == null || subtotal < BigInt.zero) return null;
      total += subtotal;
    }
    return total;
  }

  BigInt? _sumProductQuantities(List<ExtractedProduct> products) {
    if (products.isEmpty) return null;
    var total = BigInt.zero;
    for (final product in products) {
      final quantity = _quantityMilli(product.quantity.value ?? '');
      if (quantity == null || quantity < BigInt.zero) return null;
      total += quantity;
    }
    return total;
  }

  BigInt? _quantityMilli(String raw) {
    if (raw.trim().isEmpty) return null;
    final parsed = BrazilianNumberParser.parseQuantity(raw);
    if (parsed == null || parsed.isAmbiguous) return null;
    return _toScaledInteger(parsed.value, 3);
  }

  BigInt? _moneyCents(String raw) {
    if (raw.trim().isEmpty) return null;
    final parsed = BrazilianNumberParser.parseMoney(raw);
    if (parsed == null || parsed.isAmbiguous) return null;
    return _toScaledInteger(parsed.value, 2);
  }

  BigInt? _toScaledInteger(String value, int scale) {
    if (!RegExp('^-?\\d+(?:\\.\\d{1,$scale})?\$').hasMatch(value)) {
      return null;
    }
    final negative = value.startsWith('-');
    final unsigned = value.replaceFirst('-', '');
    final parts = unsigned.split('.');
    final fraction = parts.length == 1 ? '' : parts[1];
    final scaled = BigInt.tryParse(
      '${parts[0]}${fraction.padRight(scale, '0')}',
    );
    if (scaled == null) return null;
    return negative ? -scaled : scaled;
  }

  BigInt _subtotalCents(BigInt quantityMilli, BigInt priceCents) =>
      (quantityMilli * priceCents + BigInt.from(500)) ~/ BigInt.from(1000);

  String _formatCents(BigInt cents) {
    final whole = cents ~/ BigInt.from(100);
    final fraction = (cents % BigInt.from(100)).toString().padLeft(2, '0');
    return '$whole.$fraction';
  }

  ExtractedProduct _emptyProduct() => ExtractedProduct(
    code: ExtractedField<String>.notFound(),
    description: ExtractedField<String>.notFound(),
    model: ExtractedField<String>.notFound(),
    size: ExtractedField<String>.notFound(),
    color: ExtractedField<String>.notFound(),
    unit: ExtractedField<String>.notFound(),
    quantity: ExtractedField<String>.notFound(),
    unitPrice: ExtractedField<String>.notFound(),
    subtotal: ExtractedField<String>.notFound(),
    possibleSubtotalMismatch: false,
  );
}
