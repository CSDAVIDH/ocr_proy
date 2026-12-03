enum OcrStatus { recognized, illegible }

enum DocumentStyle { digitalOrPrinted, handwritten, mixed, unknown }

enum ExtractedValueSource { ocr, manual, calculated }

enum RecognitionStatus { recognized, uncertain, notFound }

class OcrRect {
  const OcrRect({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  final double left;
  final double top;
  final double width;
  final double height;
}

class OcrElement {
  const OcrElement({required this.text, required this.boundingBox});

  final String text;
  final OcrRect boundingBox;
}

class OcrLine {
  const OcrLine({
    required this.text,
    required this.boundingBox,
    required this.elements,
    this.confidence,
  });

  final String text;
  final OcrRect boundingBox;
  final List<OcrElement> elements;
  final double? confidence;
}

class OcrBlock {
  const OcrBlock({
    required this.text,
    required this.boundingBox,
    required this.lines,
    required this.recognizedLanguages,
  });

  final String text;
  final OcrRect boundingBox;
  final List<OcrLine> lines;
  final List<String> recognizedLanguages;
}

class OcrResult {
  const OcrResult({
    required this.text,
    required this.blocks,
    required this.imageWidth,
    required this.imageHeight,
    required this.status,
    required this.processedAt,
  });

  final String text;
  final List<OcrBlock> blocks;
  final int imageWidth;
  final int imageHeight;
  final OcrStatus status;
  final DateTime processedAt;
}

class ExtractedField<T> {
  const ExtractedField({
    required this.value,
    required this.source,
    required this.status,
    required this.requiresReview,
    this.confidence,
  });

  factory ExtractedField.notFound() => const ExtractedField(
    value: null,
    source: ExtractedValueSource.ocr,
    status: RecognitionStatus.notFound,
    requiresReview: true,
  );

  factory ExtractedField.manual(T? value) => ExtractedField(
    value: value,
    source: ExtractedValueSource.manual,
    status: value == null
        ? RecognitionStatus.notFound
        : RecognitionStatus.recognized,
    requiresReview: value == null,
  );

  factory ExtractedField.calculated(T? value) => ExtractedField(
    value: value,
    source: ExtractedValueSource.calculated,
    status: value == null
        ? RecognitionStatus.notFound
        : RecognitionStatus.recognized,
    requiresReview: value == null,
  );

  factory ExtractedField.recognized(
    T value, {
    ExtractedValueSource source = ExtractedValueSource.ocr,
    bool requiresReview = false,
    double? confidence,
  }) => ExtractedField(
    value: value,
    source: source,
    status: RecognitionStatus.recognized,
    requiresReview: requiresReview,
    confidence: confidence,
  );

  factory ExtractedField.uncertain(
    T value, {
    ExtractedValueSource source = ExtractedValueSource.ocr,
    double? confidence,
  }) => ExtractedField(
    value: value,
    source: source,
    status: RecognitionStatus.uncertain,
    requiresReview: true,
    confidence: confidence,
  );

  final T? value;
  final ExtractedValueSource source;
  final RecognitionStatus status;
  final bool requiresReview;
  final double? confidence;

  ExtractedField<T> withReview(bool review) => ExtractedField(
    value: value,
    source: source,
    status: status,
    requiresReview: review,
    confidence: confidence,
  );
}

class ExtractedClient {
  const ExtractedClient({
    required this.name,
    required this.document,
    required this.phone,
    required this.address,
    required this.city,
    this.neighborhood,
    this.state,
    this.cep,
    this.email,
  });

  final ExtractedField<String> name;
  final ExtractedField<String> document;
  final ExtractedField<String> phone;
  final ExtractedField<String> address;
  final ExtractedField<String> city;
  final ExtractedField<String>? neighborhood;
  final ExtractedField<String>? state;
  final ExtractedField<String>? cep;
  final ExtractedField<String>? email;

  ExtractedClient copyWith({
    ExtractedField<String>? name,
    ExtractedField<String>? document,
    ExtractedField<String>? phone,
    ExtractedField<String>? address,
    ExtractedField<String>? city,
    ExtractedField<String>? neighborhood,
    ExtractedField<String>? state,
    ExtractedField<String>? cep,
    ExtractedField<String>? email,
  }) => ExtractedClient(
    name: name ?? this.name,
    document: document ?? this.document,
    phone: phone ?? this.phone,
    address: address ?? this.address,
    city: city ?? this.city,
    neighborhood: neighborhood ?? this.neighborhood,
    state: state ?? this.state,
    cep: cep ?? this.cep,
    email: email ?? this.email,
  );
}

class ExtractedParty {
  const ExtractedParty({
    required this.name,
    required this.address,
    required this.neighborhood,
    required this.cep,
    required this.city,
    required this.state,
    required this.phone,
    required this.email,
  });

  final ExtractedField<String> name;
  final ExtractedField<String> address;
  final ExtractedField<String> neighborhood;
  final ExtractedField<String> cep;
  final ExtractedField<String> city;
  final ExtractedField<String> state;
  final ExtractedField<String> phone;
  final ExtractedField<String> email;

  ExtractedParty copyWith({
    ExtractedField<String>? name,
    ExtractedField<String>? address,
    ExtractedField<String>? neighborhood,
    ExtractedField<String>? cep,
    ExtractedField<String>? city,
    ExtractedField<String>? state,
    ExtractedField<String>? phone,
    ExtractedField<String>? email,
  }) => ExtractedParty(
    name: name ?? this.name,
    address: address ?? this.address,
    neighborhood: neighborhood ?? this.neighborhood,
    cep: cep ?? this.cep,
    city: city ?? this.city,
    state: state ?? this.state,
    phone: phone ?? this.phone,
    email: email ?? this.email,
  );
}

class ExtractedProduct {
  const ExtractedProduct({
    required this.code,
    required this.description,
    required this.model,
    required this.size,
    required this.color,
    required this.unit,
    required this.quantity,
    required this.unitPrice,
    required this.subtotal,
    required this.possibleSubtotalMismatch,
    this.serviceObservations = '',
    this.composition,
    this.garmentType,
    this.serviceType,
  });

  final ExtractedField<String> code;
  final ExtractedField<String> description;
  final ExtractedField<String> model;
  final ExtractedField<String> size;
  final ExtractedField<String> color;
  final ExtractedField<String> unit;
  final ExtractedField<String> quantity;
  final ExtractedField<String> unitPrice;
  final ExtractedField<String> subtotal;
  final bool possibleSubtotalMismatch;
  final String serviceObservations;
  final ExtractedField<String>? composition;
  final ExtractedField<String>? garmentType;
  final ExtractedField<String>? serviceType;

  ExtractedProduct copyWith({
    ExtractedField<String>? code,
    ExtractedField<String>? description,
    ExtractedField<String>? model,
    ExtractedField<String>? size,
    ExtractedField<String>? color,
    ExtractedField<String>? unit,
    ExtractedField<String>? quantity,
    ExtractedField<String>? unitPrice,
    ExtractedField<String>? subtotal,
    bool? possibleSubtotalMismatch,
    String? serviceObservations,
    ExtractedField<String>? composition,
    ExtractedField<String>? garmentType,
    ExtractedField<String>? serviceType,
  }) => ExtractedProduct(
    code: code ?? this.code,
    description: description ?? this.description,
    model: model ?? this.model,
    size: size ?? this.size,
    color: color ?? this.color,
    unit: unit ?? this.unit,
    quantity: quantity ?? this.quantity,
    unitPrice: unitPrice ?? this.unitPrice,
    subtotal: subtotal ?? this.subtotal,
    possibleSubtotalMismatch:
        possibleSubtotalMismatch ?? this.possibleSubtotalMismatch,
    serviceObservations: serviceObservations ?? this.serviceObservations,
    composition: composition ?? this.composition,
    garmentType: garmentType ?? this.garmentType,
    serviceType: serviceType ?? this.serviceType,
  );

  ExtractedProduct withManualField(String label, String value) {
    final trimmed = value.trim();
    final field = ExtractedField<String>.manual(
      trimmed.isEmpty ? null : trimmed,
    );
    return switch (label) {
      'Código' => copyWith(code: field, possibleSubtotalMismatch: false),
      'Descripción' => copyWith(
        description: field,
        possibleSubtotalMismatch: false,
      ),
      'Modelo' => copyWith(model: field, possibleSubtotalMismatch: false),
      'Talla' => copyWith(size: field, possibleSubtotalMismatch: false),
      'Color' => copyWith(color: field, possibleSubtotalMismatch: false),
      'Unidad' => copyWith(unit: field, possibleSubtotalMismatch: false),
      'Cantidad' => copyWith(quantity: field, possibleSubtotalMismatch: false),
      'Precio unitario' => copyWith(
        unitPrice: field,
        possibleSubtotalMismatch: false,
      ),
      'Subtotal' => copyWith(subtotal: field, possibleSubtotalMismatch: false),
      _ => this,
    };
  }
}

class NamedExtractedField {
  const NamedExtractedField(this.label, this.field);

  final String label;
  final ExtractedField<String> field;
}

class ExtractedOrder {
  const ExtractedOrder({
    required this.company,
    required this.orderNumber,
    required this.purchaseOrderNumber,
    required this.issueDate,
    required this.deliveryDate,
    required this.client,
    required this.products,
    required this.subtotal,
    required this.discount,
    required this.netTotal,
    required this.observations,
    this.serviceObservations = '',
    required this.materials,
    required this.accessories,
    required this.documentStyle,
    required this.warnings,
    this.workshop,
    this.additionalReference,
    this.clientDeliveryDate,
    this.totalPieceQuantity,
    this.grossTotal,
    this.otherCharges,
    this.paidAmount,
    this.pendingBalance,
  });

  final ExtractedField<String> company;
  final ExtractedField<String> orderNumber;
  final ExtractedField<String> purchaseOrderNumber;
  final ExtractedField<String> issueDate;
  final ExtractedField<String> deliveryDate;
  final ExtractedClient client;
  final List<ExtractedProduct> products;
  final ExtractedField<String> subtotal;
  final ExtractedField<String> discount;
  final ExtractedField<String> netTotal;
  final ExtractedField<String> observations;
  final String serviceObservations;
  final ExtractedField<String> materials;
  final ExtractedField<String> accessories;
  final DocumentStyle documentStyle;
  final List<String> warnings;
  final ExtractedParty? workshop;
  final ExtractedField<String>? additionalReference;
  final ExtractedField<String>? clientDeliveryDate;
  final ExtractedField<String>? totalPieceQuantity;
  final ExtractedField<String>? grossTotal;
  final ExtractedField<String>? otherCharges;
  final ExtractedField<String>? paidAmount;
  final ExtractedField<String>? pendingBalance;

  ExtractedOrder copyWith({
    ExtractedField<String>? company,
    ExtractedField<String>? orderNumber,
    ExtractedField<String>? purchaseOrderNumber,
    ExtractedField<String>? issueDate,
    ExtractedField<String>? deliveryDate,
    ExtractedClient? client,
    List<ExtractedProduct>? products,
    ExtractedField<String>? subtotal,
    ExtractedField<String>? discount,
    ExtractedField<String>? netTotal,
    ExtractedField<String>? observations,
    String? serviceObservations,
    ExtractedField<String>? materials,
    ExtractedField<String>? accessories,
    DocumentStyle? documentStyle,
    List<String>? warnings,
    ExtractedParty? workshop,
    ExtractedField<String>? additionalReference,
    ExtractedField<String>? clientDeliveryDate,
    ExtractedField<String>? totalPieceQuantity,
    ExtractedField<String>? grossTotal,
    ExtractedField<String>? otherCharges,
    ExtractedField<String>? paidAmount,
    ExtractedField<String>? pendingBalance,
  }) => ExtractedOrder(
    company: company ?? this.company,
    orderNumber: orderNumber ?? this.orderNumber,
    purchaseOrderNumber: purchaseOrderNumber ?? this.purchaseOrderNumber,
    issueDate: issueDate ?? this.issueDate,
    deliveryDate: deliveryDate ?? this.deliveryDate,
    client: client ?? this.client,
    products: products ?? this.products,
    subtotal: subtotal ?? this.subtotal,
    discount: discount ?? this.discount,
    netTotal: netTotal ?? this.netTotal,
    observations: observations ?? this.observations,
    serviceObservations: serviceObservations ?? this.serviceObservations,
    materials: materials ?? this.materials,
    accessories: accessories ?? this.accessories,
    documentStyle: documentStyle ?? this.documentStyle,
    warnings: warnings ?? this.warnings,
    workshop: workshop ?? this.workshop,
    additionalReference: additionalReference ?? this.additionalReference,
    clientDeliveryDate: clientDeliveryDate ?? this.clientDeliveryDate,
    totalPieceQuantity: totalPieceQuantity ?? this.totalPieceQuantity,
    grossTotal: grossTotal ?? this.grossTotal,
    otherCharges: otherCharges ?? this.otherCharges,
    paidAmount: paidAmount ?? this.paidAmount,
    pendingBalance: pendingBalance ?? this.pendingBalance,
  );

  ExtractedOrder withManualField(String label, String value) {
    final trimmed = value.trim();
    final field = ExtractedField<String>.manual(
      trimmed.isEmpty ? null : trimmed,
    );
    return switch (label) {
      'Empresa' => copyWith(company: field),
      'Número de orden' => copyWith(orderNumber: field),
      'Número de pedido' => copyWith(purchaseOrderNumber: field),
      'Fecha de emisión' => copyWith(issueDate: field),
      'Fecha de entrega' => copyWith(deliveryDate: field),
      'Entrega al cliente' => copyWith(clientDeliveryDate: field),
      'Referencia adicional' => copyWith(additionalReference: field),
      'Cantidad total de piezas' => copyWith(totalPieceQuantity: field),
      'Cliente' => copyWith(client: client.copyWith(name: field)),
      'Documento del cliente' => copyWith(
        client: client.copyWith(document: field),
      ),
      'Teléfono' => copyWith(client: client.copyWith(phone: field)),
      'Dirección' => copyWith(client: client.copyWith(address: field)),
      'Ciudad' => copyWith(client: client.copyWith(city: field)),
      'Bairro' => copyWith(
        client: client.copyWith(
          neighborhood: field,
        ),
      ),
      'CEP' => copyWith(client: client.copyWith(cep: field)),
      'Estado' => copyWith(client: client.copyWith(state: field)),
      'Email' => copyWith(client: client.copyWith(email: field)),
      'Subtotal general' => copyWith(subtotal: field),
      'Descuento' => copyWith(discount: field),
      'Total líquido' => copyWith(netTotal: field),
      'Observaciones' => copyWith(observations: field),
      'Materiales' => copyWith(materials: field),
      'Avíos' => copyWith(accessories: field),
      'Total bruto' => copyWith(grossTotal: field),
      'Otros cargos' => copyWith(otherCharges: field),
      'Valor pagado' => copyWith(paidAmount: field),
      'Saldo pendiente' => copyWith(pendingBalance: field),
      _ => this,
    };
  }

  List<NamedExtractedField> get fields => [
    NamedExtractedField('Empresa', company),
    NamedExtractedField('Número de orden', orderNumber),
    NamedExtractedField('Número de pedido', purchaseOrderNumber),
    NamedExtractedField('Fecha de emisión', issueDate),
    NamedExtractedField('Fecha de entrega', deliveryDate),
    NamedExtractedField('Cliente', client.name),
    NamedExtractedField('Documento del cliente', client.document),
    NamedExtractedField('Teléfono', client.phone),
    NamedExtractedField('Dirección', client.address),
    NamedExtractedField('Ciudad', client.city),
    NamedExtractedField('Subtotal general', subtotal),
    NamedExtractedField('Descuento', discount),
    NamedExtractedField('Total líquido', netTotal),
    NamedExtractedField('Observaciones', observations),
    NamedExtractedField('Materiales', materials),
    NamedExtractedField('Avíos', accessories),
  ];

  ExtractedOrder withDocumentStyle(DocumentStyle style) {
    return copyWith(
      company: _forDocumentStyle(company, style),
      orderNumber: _forDocumentStyle(orderNumber, style),
      purchaseOrderNumber: _forDocumentStyle(purchaseOrderNumber, style),
      issueDate: _forDocumentStyle(issueDate, style),
      deliveryDate: _forDocumentStyle(deliveryDate, style),
      client: client.copyWith(
        name: _forDocumentStyle(client.name, style),
        document: _forDocumentStyle(client.document, style),
        phone: _forDocumentStyle(client.phone, style),
        address: _forDocumentStyle(client.address, style),
        city: _forDocumentStyle(client.city, style),
      ),
      products: products
          .map(
            (product) => product.copyWith(
              code: _forDocumentStyle(product.code, style),
              description: _forDocumentStyle(product.description, style),
              model: _forDocumentStyle(product.model, style),
              size: _forDocumentStyle(product.size, style),
              color: _forDocumentStyle(product.color, style),
              unit: _forDocumentStyle(product.unit, style),
              quantity: _forDocumentStyle(product.quantity, style),
              unitPrice: _forDocumentStyle(product.unitPrice, style),
              subtotal: _forDocumentStyle(product.subtotal, style),
            ),
          )
          .toList(),
      subtotal: _forDocumentStyle(subtotal, style),
      discount: _forDocumentStyle(discount, style),
      netTotal: _forDocumentStyle(netTotal, style),
      observations: _forDocumentStyle(observations, style),
      serviceObservations: serviceObservations,
      materials: _forDocumentStyle(materials, style),
      accessories: _forDocumentStyle(accessories, style),
      documentStyle: style,
    );
  }
}

ExtractedField<T> _forDocumentStyle<T>(
  ExtractedField<T> field,
  DocumentStyle style,
) {
  if (field.source != ExtractedValueSource.ocr) return field;
  final requiresReview =
      field.status != RecognitionStatus.recognized ||
      style != DocumentStyle.digitalOrPrinted ||
      field.confidence == null ||
      field.confidence! < 0.75;
  return field.withReview(requiresReview);
}
