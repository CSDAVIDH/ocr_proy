import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_proy/models/ocr_models.dart';
import 'package:ocr_proy/screens/order_review_screen.dart';

void main() {
  testWidgets('shows recognition status and keeps manual corrections', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: OrderReviewScreen(
          order: _order(),
          ocrResult: _ocrResult(),
          originalImage: null,
        ),
      ),
    );

    expect(find.text('Revisar ordem de serviço'), findsOneWidget);
    await _scrollUntilBuilt(tester, find.text('Reconhecido'));
    expect(find.text('Reconhecido'), findsOneWidget);
    await _scrollUntilBuilt(tester, find.text('Revisar'));
    expect(find.text('Revisar'), findsOneWidget);

    await tester.tap(find.text('Cliente'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('order:Cliente')),
      'Ateliê corrigido',
    );
    await tester.pump();

    expect(find.text('Manual'), findsOneWidget);
    expect(find.text('Ateliê corrigido'), findsOneWidget);
  });

  testWidgets('allows adding and deleting products', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: OrderReviewScreen(
          order: _order(),
          ocrResult: _ocrResult(),
          originalImage: null,
        ),
      ),
    );
    await tester.tap(find.text('Produtos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adicionar item'));
    await tester.pumpAndSettle();

    expect(find.text('Novo produto/serviço'), findsOneWidget);
    await tester.tap(find.byTooltip('Ações do item 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remover item'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Remover'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Nenhum produto ou serviço foi reconhecido'),
      findsOneWidget,
    );
  });

  testWidgets('duplicates a product using a new editing identity', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: OrderReviewScreen(
          order: _order().copyWith(products: [_product()]),
          ocrResult: _ocrResult(),
          originalImage: null,
        ),
      ),
    );
    await tester.tap(find.text('Produtos'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ações do item 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Duplicar item'));
    await tester.pumpAndSettle();

    await _scrollUntilBuilt(tester, find.text('Produto/serviço 2'));
    expect(find.text('Produto/serviço 1'), findsOneWidget);
    expect(find.text('Produto/serviço 2'), findsOneWidget);
    await _scrollUntilBuilt(
      tester,
      find.byKey(const ValueKey('product:1:Descripción')),
    );
    expect(find.byKey(const ValueKey('product:1:Descripción')), findsOneWidget);
  });

  testWidgets('can consult the OCR text while reviewing', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: OrderReviewScreen(
          order: _order(),
          ocrResult: _ocrResult(),
          originalImage: null,
        ),
      ),
    );
    await tester.tap(find.byTooltip('Ver documento original e texto OCR'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Texto OCR'));
    await tester.pumpAndSettle();

    expect(find.text('Texto integral de auditoria'), findsOneWidget);
  });

  testWidgets('service observations are editable and survive section changes', (
    tester,
  ) async {
    final order = _order().copyWith(
      observations: ExtractedField<String>.recognized(
        'Prazo de retirada combinado',
        confidence: 0.99,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: OrderReviewScreen(
          order: order,
          ocrResult: _ocrResult(),
          originalImage: null,
        ),
      ),
    );

    final observationsField = find.byKey(const ValueKey('serviceObservations'));
    await _scrollUntilBuilt(tester, observationsField);
    expect(tester.widget<TextField>(observationsField).controller!.text, '');
    await tester.enterText(observationsField, 'Reforçar costuras');
    await tester.pump();

    await tester.tap(find.text('Cliente'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Geral'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<TextField>(observationsField).controller!.text,
      'Reforçar costuras',
    );
    expect(find.text('Prazo de retirada combinado'), findsNothing);
  });

  testWidgets('service observations enforce a 2,000 character limit', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: OrderReviewScreen(
          order: _order(),
          ocrResult: _ocrResult(),
          originalImage: null,
        ),
      ),
    );
    final field = find.byKey(const ValueKey('serviceObservations'));
    await _scrollUntilBuilt(tester, field);
    await tester.enterText(field, 'x' * 2005);
    await tester.pump();

    expect(tester.widget<TextField>(field).controller!.text.length, 2000);
    expect(find.text('2000/2000'), findsOneWidget);
  });
}

Future<void> _scrollUntilBuilt(WidgetTester tester, Finder target) async {
  for (var attempt = 0; attempt < 8 && target.evaluate().isEmpty; attempt++) {
    await tester.drag(find.byType(ListView).first, const Offset(0, -350));
    await tester.pumpAndSettle();
  }
  expect(target, findsWidgets);
}

ExtractedProduct _product() => ExtractedProduct(
  code: ExtractedField<String>.notFound(),
  description: ExtractedField<String>.recognized(
    'Ajuste de barra',
    confidence: 0.99,
  ),
  model: ExtractedField<String>.notFound(),
  size: ExtractedField<String>.notFound(),
  color: ExtractedField<String>.notFound(),
  unit: ExtractedField<String>.notFound(),
  quantity: ExtractedField<String>.recognized('2', confidence: 0.99),
  unitPrice: ExtractedField<String>.recognized('25.00', confidence: 0.99),
  subtotal: ExtractedField<String>.recognized('50.00', confidence: 0.99),
  possibleSubtotalMismatch: false,
  serviceObservations: 'Usar linha azul',
);

ExtractedOrder _order() => ExtractedOrder(
  company: ExtractedField<String>.recognized(
    'Oficina Aurora',
    confidence: 0.99,
  ),
  orderNumber: ExtractedField<String>.uncertain('OS-01', confidence: 0.42),
  purchaseOrderNumber: ExtractedField<String>.notFound(),
  issueDate: ExtractedField<String>.notFound(),
  deliveryDate: ExtractedField<String>.notFound(),
  client: ExtractedClient(
    name: ExtractedField<String>.recognized(
      'Cliente de prueba',
      confidence: 0.99,
    ),
    document: ExtractedField<String>.notFound(),
    phone: ExtractedField<String>.notFound(),
    address: ExtractedField<String>.notFound(),
    city: ExtractedField<String>.notFound(),
  ),
  products: const [],
  subtotal: ExtractedField<String>.notFound(),
  discount: ExtractedField<String>.notFound(),
  netTotal: ExtractedField<String>.notFound(),
  observations: ExtractedField<String>.notFound(),
  materials: ExtractedField<String>.notFound(),
  accessories: ExtractedField<String>.notFound(),
  documentStyle: DocumentStyle.unknown,
  warnings: const [],
);

OcrResult _ocrResult() => OcrResult(
  text: 'Texto integral de auditoria',
  blocks: const [],
  imageWidth: 100,
  imageHeight: 200,
  status: OcrStatus.recognized,
  processedAt: DateTime.utc(2026, 11, 9),
);
