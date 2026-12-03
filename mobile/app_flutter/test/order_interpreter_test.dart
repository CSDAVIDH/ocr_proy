import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_proy/models/ocr_models.dart';
import 'package:ocr_proy/services/order_interpreter.dart';
import 'package:ocr_proy/utils/brazilian_number_parser.dart';

void main() {
  const interpreter = OrderInterpreter();

  group('OrderInterpreter', () {
    test(
      'reconstructs the reference OCR document without inventing values',
      () {
        final result = interpreter.interpret(
          _result([_line(_realCaseOcrText())]),
        );

        expect(
          result.workshop?.name.value,
          'Facção David Hilarion Condori Sullcani',
        );
        expect(result.workshop?.address.value, 'RUA PASCHOAL BRUNO');
        expect(result.workshop?.cep.value, '38410-510');
        expect(result.workshop?.city.value, 'Uberlândia');
        expect(result.workshop?.state.value, 'MG');
        expect(result.client.name.value, 'Centro Educacional Hyarte-ML Ltda');
        expect(result.orderNumber.value, '17829');
        expect(result.purchaseOrderNumber.value, '156166');
        expect(result.additionalReference?.value, '795');
        expect(result.issueDate.value, '2026-11-10');
        expect(result.deliveryDate.value, '2026-11-10');
        expect(result.clientDeliveryDate?.value, '2026-11-21');
        expect(result.products, hasLength(8));
        expect(result.products.first.description.value, contains('Camisete'));
        expect(result.products.first.quantity.value, '10');
        expect(result.products.first.unitPrice.value, '9.50');
        expect(result.products.first.subtotal.value, '95.00');
        expect(result.products[5].quantity.value, '20');
        expect(result.products[5].subtotal.value, '180.00');
        expect(result.products[6].color.value, 'Cinza');
        expect(result.products[7].size.status, RecognitionStatus.notFound);
        expect(result.subtotal.value, '1025.00');
        expect(result.discount.value, '0.00');
        expect(result.netTotal.value, '1025.00');
        expect(result.accessories.value, contains('Velcro'));
        expect(result.warnings, isNotEmpty);
      },
    );

    test('extracts labeled fields, dates, and multiple printed table rows', () {
      final result = interpreter.interpret(_printedOrder());

      expect(result.company.value, 'Oficina Aurora');
      expect(result.orderNumber.value, 'OS-2026-007');
      expect(result.purchaseOrderNumber.value, 'PV-2026-03');
      expect(result.issueDate.value, '2026-11-09');
      expect(result.deliveryDate.value, '2026-11-15');
      expect(result.client.name.value, 'Cliente de prueba');
      expect(result.client.phone.value, '+55 11 3000-0000');
      expect(result.client.city.value, 'São Paulo');
      expect(result.subtotal.value, '110.00');
      expect(result.discount.value, '10.00');
      expect(result.netTotal.value, '100.00');
      expect(result.products, hasLength(2));
      expect(result.products.first.quantity.value, '2');
      expect(result.products.first.unitPrice.value, '25.00');
      expect(result.products.first.subtotal.value, '50.00');
      expect(result.products.last.quantity.value, '1.5');
      expect(result.products.last.subtotal.value, '60.00');
    });

    test('does not assign emission date as delivery date', () {
      final result = interpreter.interpret(
        _result([_line('Data de emissão: 09/11/2026')]),
      );

      expect(result.issueDate.value, '2026-11-09');
      expect(result.deliveryDate.status, RecognitionStatus.notFound);
    });

    test('marks handwritten and mixed document fields for review', () {
      final result = _printedOrder();
      final handwritten = interpreter.interpret(
        result,
        documentStyle: DocumentStyle.handwritten,
      );
      final mixed = interpreter.interpret(
        result,
        documentStyle: DocumentStyle.mixed,
      );

      expect(handwritten.orderNumber.requiresReview, isTrue);
      expect(handwritten.orderNumber.source, ExtractedValueSource.ocr);
      expect(mixed.products.first.description.requiresReview, isTrue);
      expect(mixed.documentStyle, DocumentStyle.mixed);
    });

    test('leaves absent fields missing rather than inventing values', () {
      final result = interpreter.interpret(_result([_line('Ficha simples')]));

      expect(result.orderNumber.value, isNull);
      expect(result.deliveryDate.value, isNull);
      expect(result.client.document.status, RecognitionStatus.notFound);
      expect(result.client.document.requiresReview, isTrue);
      expect(result.products, isEmpty);
    });

    test(
      'stores manual corrections with their source and preserves them by style',
      () {
        final result = interpreter
            .interpret(_result([_line('Ficha simple')]))
            .withManualField('Cliente', 'María de prueba')
            .withDocumentStyle(DocumentStyle.mixed)
            .withDocumentStyle(DocumentStyle.digitalOrPrinted);

        expect(result.client.name.value, 'María de prueba');
        expect(result.client.name.source, ExtractedValueSource.manual);
        expect(result.client.name.requiresReview, isFalse);
        expect(result.orderNumber.status, RecognitionStatus.notFound);
        expect(result.orderNumber.requiresReview, isTrue);

        final product = interpreter
            .interpret(_printedOrder())
            .products
            .first
            .withManualField('Cantidad', '3');
        expect(product.quantity.value, '3');
        expect(product.quantity.source, ExtractedValueSource.manual);
        expect(product.possibleSubtotalMismatch, isFalse);
      },
    );

    test('flags a possible subtotal mismatch without replacing values', () {
      final result = interpreter.interpret(
        _result(
          [_line('Produtos')],
          extraBlocks: [
            _tableBlock([
              _tableLine(
                ['Descripción', 'Cantidad', 'Precio unitario', 'Subtotal'],
                [50, 150, 240, 330],
              ),
              _tableLine(
                ['Calça', '2', 'R\$ 25,00', 'R\$ 60,00'],
                [50, 150, 240, 330],
              ),
            ]),
          ],
        ),
      );

      expect(result.products, hasLength(1));
      expect(result.products.single.quantity.value, '2');
      expect(result.products.single.subtotal.value, '60.00');
      expect(result.products.single.possibleSubtotalMismatch, isTrue);
      expect(result.warnings, isNotEmpty);
    });

    test('does not claim text was extracted from an illegible document', () {
      final result = interpreter.interpret(
        _result(const [], text: '', status: OcrStatus.illegible),
      );

      expect(result.company.value, isNull);
      expect(result.products, isEmpty);
      expect(result.warnings, contains(contains('No se reconoció texto')));
    });
  });

  group('BrazilianNumberParser', () {
    test('normalizes Brazilian BRL thousands and decimal separators', () {
      expect(
        BrazilianNumberParser.parseMoney('R\$ 1.234,56')?.value,
        '1234.56',
      );
      expect(BrazilianNumberParser.parseMoney('R\$ 25,00')?.value, '25.00');
      expect(BrazilianNumberParser.parseMoney('R\$ 2.500')?.value, '2500.00');
      expect(BrazilianNumberParser.parseMoney('1.234')?.value, '1234.00');
    });

    test(
      'keeps three-decimal quantities reviewable when dot notation is ambiguous',
      () {
        final parsed = BrazilianNumberParser.parseQuantity('2.500');

        expect(parsed?.value, '2.5');
        expect(parsed?.isAmbiguous, isTrue);
        expect(BrazilianNumberParser.parseQuantity('1,250')?.value, '1.25');
      },
    );

    test('normalizes supported Brazilian and ISO date formats', () {
      expect(BrazilianDateParser.normalize('09/11/2026'), '2026-11-09');
      expect(BrazilianDateParser.normalize('9-11-2026'), '2026-11-09');
      expect(BrazilianDateParser.normalize('2026-11-09'), '2026-11-09');
      expect(BrazilianDateParser.normalize('31/02/2026'), isNull);
    });
  });
}

OcrResult _printedOrder() {
  final table = _tableBlock([
    _tableLine(
      [
        'Código',
        'Descrição',
        'Tamanho',
        'Quantidade',
        'Preço unitário',
        'Subtotal',
      ],
      [10, 60, 120, 180, 260, 340],
    ),
    _tableLine(
      ['001', 'Camisa', 'M', '2', 'R\$ 25,00', 'R\$ 50,00'],
      [10, 60, 120, 180, 260, 340],
    ),
    _tableLine(
      ['002', 'Calça', '38', '1,5', 'R\$ 40,00', 'R\$ 60,00'],
      [10, 60, 120, 180, 260, 340],
    ),
  ]);
  final fields = [
    _line('Empresa: Oficina Aurora'),
    _line('Nº da ordem: OS-2026-007'),
    _line('Número do pedido: PV-2026-03'),
    _line('Data de emissão: 09/11/2026'),
    _line('Data de entrega: 15-11-2026'),
    _line('Cliente: Cliente de prueba'),
    _line('Telefone: +55 11 3000-0000'),
    _line('Cidade: São Paulo'),
    _line('Subtotal geral: R\$ 110,00'),
    _line('Desconto: R\$ 10,00'),
    _line('Total líquido: R\$ 100,00'),
  ];
  return _result(fields, extraBlocks: [table]);
}

OcrBlock _tableBlock(List<OcrLine> lines) => OcrBlock(
  text: lines.map((line) => line.text).join('\n'),
  boundingBox: _rect(0, 0, 400, 100),
  recognizedLanguages: const ['pt'],
  lines: lines,
);

OcrResult _result(
  List<OcrLine> lines, {
  String? text,
  OcrStatus status = OcrStatus.recognized,
  List<OcrBlock> extraBlocks = const [],
}) {
  final blocks = [
    ...lines.map(
      (line) => OcrBlock(
        text: line.text,
        boundingBox: line.boundingBox,
        lines: [line],
        recognizedLanguages: const ['pt'],
      ),
    ),
    ...extraBlocks,
  ];
  return OcrResult(
    text: text ?? blocks.map((block) => block.text).join('\n'),
    blocks: blocks,
    imageWidth: 1200,
    imageHeight: 1600,
    status: status,
    processedAt: DateTime.utc(2026, 11, 9),
  );
}

OcrLine _line(String text) => OcrLine(
  text: text,
  boundingBox: _rect(0, 0, 300, 20),
  elements: const [],
  confidence: 0.98,
);

OcrLine _tableLine(List<String> labels, List<double> centers) => OcrLine(
  text: labels.join(' '),
  boundingBox: _rect(0, 0, 400, 20),
  confidence: 0.98,
  elements: [
    for (var index = 0; index < labels.length; index++)
      OcrElement(
        text: labels[index],
        boundingBox: _rect(centers[index] - 12, 0, 24, 20),
      ),
  ],
);

OcrRect _rect(double left, double top, double width, double height) =>
    OcrRect(left: left, top: top, width: width, height: height);

String _realCaseOcrText() => '''
FACÇÃO
EONE :
SNDERECO: RUA PASCHOAL BRUNO
CLIENTE:
PEDIDO:
BAIRRO: SNTA LUZIS
CEP: 38410-510 Fone: :(34) 3219-7748
FACCÃO DAVID HILARION CONDORI SULLCANI
CENTRO EDUCACIONAL HYARTE-MI LTD
OGRE! UNIFORMES
N°795
40CAMISETE FEMININA M/L 11š POLIESTER 19 ALGODAO
48ELASTANO- Cor: OFF-WHITE - Tam (PP)
1403|CALCA CEC HELANCA 100%POLIESTER
(GG)
40CAMISETE FEMININA M/C ACIMA DO GG 17% POLIRSTER 19%PC
ALGODAO 43ELASTANO Cor: OFF-WHITE Tam (XG)
40CAMISETE FEMININA M/C ACIMA DO GG 17% POLIESTER 19% PC
ALGODAO 43ELASTANO Cor: OFF-WHITE
Tam (XXG)
40CAMISETE FEMININA M/L ACIMA DO GG 17% POLIESTER 19
ALGODAO 48ELASTANO Cor: OFF-WHITE Tam (XG)
40CAMISETE FEMININA M/L ACIMA DO GG 17% POLIESTER 19
ALGODAO 48ELASTANO Cor: OFF-WHITE Tam (XXG)
1403CALCA CEC HELANCA 100POLIESTER
1403CALCA CEC HELANCA ACIMA DO GG 100POLIESTER
CINZA - Tam (XG)
ELASTICOsETIQUETAS
N°795
Cor: CINZA
FACÇÃO FACÇA0 DAVID HILARION CONDORI SULLCANI
ENDEREÇO: RUA PASCHOAL BRUNO
BAIRRO: SANTA LUZIS
CEP:
CIDADE: UBERILANDIA
TOTAL GERAL.
SUB
CENTRO EDUCACIONAL HYARTE-ML ITDA
156166
QUANT. PC:
110
ENTREGA CIIENTE: 21/11/2026
ENTREGA SERVICO: 10/11/2026
Tam PC
DESCONTO:
TOTAL LIQUIDO:
ORDEM DE SERVICOS
CIDADE:
DATA : 10/11/2026
10
FACÇÃO DAVID HILARION CONDORI SULLCANI
20
20
10
10
20
10
N°17829
10
110
LinhaFio
UBERLANDIA
10/11/2026 08:53:05
9,50
9,50
9,50
9,50
9,50
9,00
9,00
9,00
VLR TOTAL
95,00
190,00
190,00
95,00
95,00
180,00
90,00
90,00
1.025,00
0,00
1.025,00
ENTREGA CLIENTE: 21/11/2026
ENTREGA SERVIÇO: 10/11/2026
Velcro
Pag.1 de 1
''';
