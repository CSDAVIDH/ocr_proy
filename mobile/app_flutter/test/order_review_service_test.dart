import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_proy/models/ocr_models.dart';
import 'package:ocr_proy/services/order_review_service.dart';

void main() {
  const service = OrderReviewService();

  group('OrderReviewService', () {
    test('manual edits keep provenance and allow optional empty fields', () {
      final order = _order();
      final updated = service.updateField(order, 'Cliente', 'Ateliê Aurora');
      final cleared = service.updateField(updated, 'Teléfono', '');

      expect(updated.client.name.value, 'Ateliê Aurora');
      expect(updated.client.name.source, ExtractedValueSource.manual);
      expect(cleared.client.phone.value, isNull);
      expect(cleared.client.phone.source, ExtractedValueSource.manual);
      expect(service.validate(cleared).canConfirm, isTrue);
    });

    test('keeps service observations separate from OCR order observations', () {
      final order = _order().copyWith(
        observations: _recognized('Retirada combinada para sexta-feira'),
      );
      final updated = service.updateServiceObservations(
        order,
        'Reforçar costuras.',
      );

      expect(updated.serviceObservations, 'Reforçar costuras.');
      expect(updated.observations.value, 'Retirada combinada para sexta-feira');
    });

    test('limits service observations to 2,000 Unicode characters', () {
      final text = 'a' * (OrderReviewService.serviceObservationsMaxLength + 5);
      final updated = service.updateServiceObservations(_order(), text);

      expect(
        updated.serviceObservations.length,
        OrderReviewService.serviceObservationsMaxLength,
      );
      expect(updated.serviceObservations, text.substring(0, 2000));
    });

    test('recalculates the net total from an edited discount', () {
      final order = _order().copyWith(
        subtotal: _recognized('100.00'),
        netTotal: _recognized('90.00'),
      );
      final updated = service.updateField(order, 'Descuento', '15,00');

      expect(updated.subtotal.value, '100.00');
      expect(updated.netTotal.value, '85.00');
      expect(updated.netTotal.source, ExtractedValueSource.calculated);
    });

    test('adds and removes products without retaining stale totals', () {
      final order = _order(products: [_product('2', '25.00', '50.00')]);
      final withProduct = service.addProduct(order);
      expect(withProduct.products, hasLength(2));
      expect(withProduct.subtotal.value, '50.00');
      expect(withProduct.subtotal.requiresReview, isTrue);

      final removed = service.removeProduct(withProduct, 1);
      expect(removed.products, hasLength(1));
      expect(removed.subtotal.value, '50.00');
      expect(removed.netTotal.value, '40.00');
      expect(service.removeProduct(removed, 9), same(removed));
    });

    test('duplicates product details and recalculates totals independently', () {
      final product = _product('2', '25.00', '50.00').copyWith(
        serviceObservations: 'Usar linha azul',
      );
      final order = _order(products: [product]);
      final duplicated = service.duplicateProduct(order, 0);

      expect(duplicated.products, hasLength(2));
      expect(duplicated.products[1].serviceObservations, 'Usar linha azul');
      expect(duplicated.subtotal.value, '100.00');
      expect(duplicated.netTotal.value, '90.00');

      final edited = service.updateProductServiceObservations(
        duplicated,
        1,
        'Usar linha branca',
      );
      expect(edited.products[0].serviceObservations, 'Usar linha azul');
      expect(edited.products[1].serviceObservations, 'Usar linha branca');
      expect(service.duplicateProduct(order, -1), same(order));
    });

    test('recalculates product and order totals using decimal integers', () {
      final order = _order(
        products: [
          _product('2', '25.00', '50.00'),
          _product('1.5', '40.00', '60.00'),
        ],
      );
      final updated = service.updateProductField(order, 0, 'Cantidad', '3');

      expect(updated.products.first.subtotal.value, '75.00');
      expect(
        updated.products.first.subtotal.source,
        ExtractedValueSource.calculated,
      );
      expect(updated.subtotal.value, '135.00');
      expect(updated.netTotal.value, '125.00');

      final repriced = service.updateProductField(
        updated,
        0,
        'Precio unitario',
        '30,00',
      );
      expect(repriced.products.first.subtotal.value, '90.00');
      expect(repriced.subtotal.value, '150.00');
      expect(repriced.netTotal.value, '140.00');
    });

    test('validates positive quantities, nonnegative prices, and dates', () {
      final order = _order(
        products: [_product('0', '-1.00', '0.00')],
      ).withManualField('Fecha de emisión', '31/02/2026');

      final validation = service.validate(order);
      expect(validation.canConfirm, isFalse);
      expect(validation.errors, hasLength(3));
    });

    test('reports inconsistent totals without silently accepting them', () {
      final order = _order(products: [_product('2', '25.00', '40.00')]);

      final validation = service.validate(order);
      expect(validation.canConfirm, isTrue);
      expect(validation.warnings, isNotEmpty);
    });

    test('retains the original image reference in the in-memory result', () {
      final order = service.updateServiceObservations(
        _order(),
        'Usar linha azul-marinho',
      );
      final result = service.confirm(
        order: order,
        ocrResult: _ocrResult(),
        originalImagePath: '/tmp/original-order.jpg',
        confirmedAt: DateTime.utc(2026, 11, 9),
      );

      expect(result, isNotNull);
      expect(result!.originalImagePath, '/tmp/original-order.jpg');
      expect(result.ocrResult.text, 'Texto OCR original');
      expect(result.order.serviceObservations, 'Usar linha azul-marinho');
      expect(result.confirmedAt, DateTime.utc(2026, 11, 9));
    });

    test('refuses to create a confirmed result when validation fails', () {
      final order = _order().withManualField('Fecha de entrega', '31/13/2026');

      expect(
        service.confirm(
          order: order,
          ocrResult: _ocrResult(),
          originalImagePath: null,
        ),
        isNull,
      );
    });
  });
}

ExtractedOrder _order({List<ExtractedProduct> products = const []}) =>
    ExtractedOrder(
      company: _recognized('Oficina Aurora'),
      orderNumber: ExtractedField<String>.notFound(),
      purchaseOrderNumber: ExtractedField<String>.notFound(),
      issueDate: ExtractedField<String>.notFound(),
      deliveryDate: ExtractedField<String>.notFound(),
      client: ExtractedClient(
        name: _recognized('Cliente de prueba'),
        document: ExtractedField<String>.notFound(),
        phone: ExtractedField<String>.notFound(),
        address: ExtractedField<String>.notFound(),
        city: ExtractedField<String>.notFound(),
      ),
      products: products,
      subtotal: products.isEmpty
          ? ExtractedField<String>.notFound()
          : _recognized('50.00'),
      discount: _recognized('10.00'),
      netTotal: _recognized('40.00'),
      observations: ExtractedField<String>.notFound(),
      materials: ExtractedField<String>.notFound(),
      accessories: ExtractedField<String>.notFound(),
      documentStyle: DocumentStyle.digitalOrPrinted,
      warnings: const [],
    );

ExtractedProduct _product(String quantity, String price, String subtotal) =>
    ExtractedProduct(
      code: ExtractedField<String>.notFound(),
      description: _recognized('Produto'),
      model: ExtractedField<String>.notFound(),
      size: ExtractedField<String>.notFound(),
      color: ExtractedField<String>.notFound(),
      unit: ExtractedField<String>.notFound(),
      quantity: _recognized(quantity),
      unitPrice: _recognized(price),
      subtotal: _recognized(subtotal),
      possibleSubtotalMismatch: false,
    );

ExtractedField<String> _recognized(String value) =>
    ExtractedField<String>.recognized(value, confidence: 0.99);

OcrResult _ocrResult() => OcrResult(
  text: 'Texto OCR original',
  blocks: const [],
  imageWidth: 100,
  imageHeight: 200,
  status: OcrStatus.recognized,
  processedAt: DateTime.utc(2026, 11, 9),
);
