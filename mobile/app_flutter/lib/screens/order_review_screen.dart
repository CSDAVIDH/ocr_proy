import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/ocr_models.dart';
import '../services/order_review_service.dart';
import '../utils/brazilian_number_parser.dart';

class OrderReviewScreen extends StatefulWidget {
  const OrderReviewScreen({
    required this.order,
    required this.ocrResult,
    required this.originalImage,
    super.key,
  });

  final ExtractedOrder order;
  final OcrResult ocrResult;
  final File? originalImage;

  @override
  State<OrderReviewScreen> createState() => _OrderReviewScreenState();
}

class _OrderReviewScreenState extends State<OrderReviewScreen> {
  static const _reviewService = OrderReviewService();

  late ExtractedOrder _order = widget.order;
  late DocumentStyle _documentStyle = widget.order.documentStyle;
  late List<int> _productIds = List.generate(_order.products.length, (i) => i);
  final _controllers = <String, TextEditingController>{};
  int _nextProductId = 0;
  ReviewedOrder? _reviewedOrder;

  int get _fieldsToReview =>
      [
            ..._order.fields.map((field) => field.field),
            for (final product in _order.products) ...[
              product.code,
              product.description,
              product.model,
              product.size,
              product.color,
              product.unit,
              product.quantity,
              product.unitPrice,
              product.subtotal,
            ],
          ]
          .where(
            (field) =>
                field.status == RecognitionStatus.uncertain ||
                (field.source == ExtractedValueSource.ocr &&
                    field.requiresReview &&
                    field.status == RecognitionStatus.recognized),
          )
          .length;

  @override
  void initState() {
    super.initState();
    _nextProductId = _productIds.length;
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerFor(String key, String? value) =>
      _controllers.putIfAbsent(
        key,
        () => TextEditingController(text: _displayValue(key, value)),
      );

  String _displayValue(String key, String? value) {
    if (value == null || value.isEmpty) return '';
    if (key.endsWith('Fecha de emisión') || key.endsWith('Fecha de entrega')) {
      final date = BrazilianDateParser.normalize(value);
      if (date != null) {
        final parts = date.split('-');
        return '${parts[2]}/${parts[1]}/${parts[0]}';
      }
    }
    if (key.endsWith('Subtotal general') ||
        key.endsWith('Descuento') ||
        key.endsWith('Total líquido') ||
        key.endsWith('Preço unitário') ||
        key.endsWith('Subtotal')) {
      final parsed = BrazilianNumberParser.parseMoney(value);
      if (parsed != null && !parsed.isAmbiguous) {
        return 'R\$ ${_formatBrazilianMoney(parsed.value)}';
      }
    }
    if (key.endsWith('Quantidade')) {
      return value.replaceAll('.', ',');
    }
    return value;
  }

  String _formatBrazilianMoney(String normalized) {
    final parts = normalized.split('.');
    final whole = parts.first.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    final fraction = (parts.length == 1 ? '' : parts[1]).padRight(2, '0');
    return '$whole,$fraction';
  }

  void _updateField(String label, String value) {
    setState(() {
      _order = _reviewService.updateField(_order, label, value);
      _reviewedOrder = null;
      _syncCalculatedControllers();
    });
  }

  void _updateWorkshopField(String label, String value) {
    final workshop = _order.workshop;
    if (workshop == null) return;
    final field = ExtractedField<String>.manual(
      value.trim().isEmpty ? null : value.trim(),
    );
    final updated = switch (label) {
      'Nome da facção' => workshop.copyWith(name: field),
      'Endereço da facção' => workshop.copyWith(address: field),
      'Bairro da facção' => workshop.copyWith(neighborhood: field),
      'CEP da facção' => workshop.copyWith(cep: field),
      'Cidade da facção' => workshop.copyWith(city: field),
      'UF da facção' => workshop.copyWith(state: field),
      'Telefone da facção' => workshop.copyWith(phone: field),
      _ => workshop,
    };
    setState(() {
      _order = _order.copyWith(workshop: updated);
      _reviewedOrder = null;
    });
  }

  void _updateProductField(int index, String label, String value) {
    setState(() {
      _order = _reviewService.updateProductField(_order, index, label, value);
      _reviewedOrder = null;
      _syncCalculatedControllers();
    });
  }

  void _addProduct() {
    setState(() {
      _order = _reviewService.addProduct(_order);
      _productIds = [..._productIds, _nextProductId++];
      _reviewedOrder = null;
      _syncCalculatedControllers();
    });
  }

  void _duplicateProduct(int index) {
    setState(() {
      _order = _reviewService.duplicateProduct(_order, index);
      _productIds = [
        ..._productIds.take(index + 1),
        _nextProductId++,
        ..._productIds.skip(index + 1),
      ];
      _reviewedOrder = null;
      _syncCalculatedControllers();
    });
  }

  void _removeProduct(int index) {
    setState(() {
      _order = _reviewService.removeProduct(_order, index);
      _productIds = [..._productIds]..removeAt(index);
      _reviewedOrder = null;
      _syncCalculatedControllers();
    });
  }

  Future<void> _confirmRemoveProduct(int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remover produto/serviço?'),
        content: Text('O item ${index + 1} será removido desta revisão.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) _removeProduct(index);
  }

  void _updateProductObservations(int index, String value) {
    setState(() {
      _order = _reviewService.updateProductServiceObservations(
        _order,
        index,
        value,
      );
      _reviewedOrder = null;
    });
  }

  void _syncCalculatedControllers() {
    _setControllerText('order:Subtotal general', _order.subtotal.value);
    _setControllerText('order:Total líquido', _order.netTotal.value);
    for (var index = 0; index < _order.products.length; index++) {
      final id = _productIds[index];
      _setControllerText(
        'product:$id:Subtotal',
        _order.products[index].subtotal.value,
      );
    }
  }

  void _setControllerText(String key, String? value) {
    final controller = _controllers[key];
    if (controller == null) return;
    final text = _displayValue(key, value);
    if (controller.text == text) return;
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  Future<void> _confirmReview() async {
    final validation = _reviewService.validate(_order);
    if (!validation.canConfirm) {
      setState(() {});
      return;
    }
    if (validation.warnings.isNotEmpty) {
      final continueReview = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Atenção aos totais'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: validation.warnings
                  .map(
                    (warning) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(warning),
                    ),
                  )
                  .toList(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Voltar para corrigir'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirmar mesmo assim'),
            ),
          ],
        ),
      );
      if (continueReview != true || !mounted) return;
    }
    final reviewed = _reviewService.confirm(
      order: _order,
      ocrResult: widget.ocrResult,
      originalImagePath: widget.originalImage?.path,
    );
    if (reviewed == null) return;
    setState(() => _reviewedOrder = reviewed);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.check_circle_outline),
        title: const Text('Revisão confirmada'),
        content: const Text(
          'Os dados validados estão prontos e permanecem apenas na memória. '
          'Nenhuma ordem foi enviada ou salva.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Continuar revisando'),
          ),
        ],
      ),
    );
  }

  Future<void> _showOriginalDocument() async {
    final image = widget.originalImage;
    await showDialog<void>(
      context: context,
      builder: (context) => Dialog.fullscreen(
        child: DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Documento original'),
              bottom: const TabBar(
                tabs: [
                  Tab(text: 'Fotografia'),
                  Tab(text: 'Texto OCR'),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                image == null
                    ? const Center(
                        child: Text('Nenhuma fotografia original disponível.'),
                      )
                    : InteractiveViewer(
                        minScale: 0.8,
                        maxScale: 5,
                        child: Center(
                          child: Image.file(
                            image,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) =>
                                const Text('Não foi possível abrir a imagem.'),
                          ),
                        ),
                      ),
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: SelectableText(
                    widget.ocrResult.text.isEmpty
                        ? 'Nenhum texto foi reconhecido.'
                        : widget.ocrResult.text,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final validation = _reviewService.validate(_order);
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Revisar ordem de serviço'),
          actions: [
            IconButton(
              tooltip: 'Ver documento original e texto OCR',
              onPressed: _showOriginalDocument,
              icon: const Icon(Icons.document_scanner_outlined),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Geral'),
              Tab(text: 'Cliente'),
              Tab(text: 'Produtos'),
              Tab(text: 'Totais'),
              Tab(text: 'Aviamentos'),
            ],
          ),
        ),
        body: Column(
          children: [
            _reviewHeader(),
            if (validation.errors.isNotEmpty ||
                validation.warnings.isNotEmpty ||
                _order.warnings.isNotEmpty)
              _ValidationBanner(
                validation: validation,
                ocrWarnings: _order.warnings,
              ),
            Expanded(
              child: TabBarView(
                children: [
                  _generalTab(),
                  _clientTab(),
                  _productsTab(),
                  _totalsTab(),
                  _accessoriesTab(),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: validation.canConfirm ? _confirmReview : null,
            icon: const Icon(Icons.check),
            label: Text(
              _reviewedOrder == null
                  ? 'Confirmar revisão'
                  : 'Revisão confirmada · continuar',
            ),
          ),
        ),
      ),
    );
  }

  Widget _reviewHeader() {
    final theme = Theme.of(context);
    final issueDate = _order.issueDate.value;
    final deliveryDate = _order.deliveryDate.value;
    final clientDeliveryDate = _order.clientDeliveryDate?.value;
    final orderNumber = _order.orderNumber.value;
    final purchaseOrderNumber = _order.purchaseOrderNumber.value;
    final additionalReference = _order.additionalReference?.value;
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Icon(
                  Icons.document_scanner_outlined,
                  color: theme.colorScheme.primary,
                ),
                Text(
                  'Conferência da leitura OCR',
                  style: theme.textTheme.titleMedium,
                ),
                _ReviewStatusChip(fieldsToReview: _fieldsToReview),
              ],
            ),
            if ((issueDate?.trim().isNotEmpty ?? false) ||
                (deliveryDate?.trim().isNotEmpty ?? false) ||
                (clientDeliveryDate?.trim().isNotEmpty ?? false) ||
                (orderNumber?.trim().isNotEmpty ?? false) ||
                (purchaseOrderNumber?.trim().isNotEmpty ?? false) ||
                (additionalReference?.trim().isNotEmpty ?? false)) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (orderNumber?.trim().isNotEmpty ?? false)
                    _metadataChip(Icons.tag_outlined, 'Ordem', orderNumber!),
                  if (purchaseOrderNumber?.trim().isNotEmpty ?? false)
                    _metadataChip(
                      Icons.shopping_bag_outlined,
                      'Pedido',
                      purchaseOrderNumber!,
                    ),
                  if (additionalReference?.trim().isNotEmpty ?? false)
                    _metadataChip(
                      Icons.bookmark_border,
                      'Referência',
                      additionalReference!,
                    ),
                  if (issueDate?.trim().isNotEmpty ?? false)
                    _metadataChip(
                      Icons.event_outlined,
                      'Emissão',
                      _displayValue('order:Fecha de emisión', issueDate),
                    ),
                  if (deliveryDate?.trim().isNotEmpty ?? false)
                    _metadataChip(
                      Icons.event_available_outlined,
                      'Entrega',
                      _displayValue('order:Fecha de entrega', deliveryDate),
                    ),
                  if (clientDeliveryDate?.trim().isNotEmpty ?? false)
                    _metadataChip(
                      Icons.local_shipping_outlined,
                      'Entrega ao cliente',
                      _displayValue(
                        'order:Entrega al cliente',
                        clientDeliveryDate,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _metadataChip(IconData icon, String label, String value) => Chip(
    avatar: Icon(icon, size: 18),
    label: Text('$label: $value'),
    visualDensity: VisualDensity.compact,
  );

  Widget _sectionHeading(String title, {String? subtitle}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ],
    ),
  );

  Widget _generalTab() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      _sectionHeading('Dados da ordem'),
      _documentStyleSelector(),
      const SizedBox(height: 12),
      for (final field in [
        NamedExtractedField('Empresa', _order.company),
        NamedExtractedField('Número de orden', _order.orderNumber),
        NamedExtractedField('Número de pedido', _order.purchaseOrderNumber),
        NamedExtractedField(
          'Referencia adicional',
          _order.additionalReference ?? ExtractedField<String>.notFound(),
        ),
        NamedExtractedField('Fecha de emisión', _order.issueDate),
        NamedExtractedField('Fecha de entrega', _order.deliveryDate),
        NamedExtractedField(
          'Entrega al cliente',
          _order.clientDeliveryDate ?? ExtractedField<String>.notFound(),
        ),
        NamedExtractedField(
          'Cantidad total de piezas',
          _order.totalPieceQuantity ?? ExtractedField<String>.notFound(),
        ),
      ])
        _fieldEditor(
          key: 'order:${field.label}',
          label: _portugueseLabel(field.label),
          field: field.field,
          onChanged: (value) => _updateField(field.label, value),
        ),
      if (_order.workshop != null) ...[
        const SizedBox(height: 4),
        Card(
          margin: EdgeInsets.zero,
          child: ExpansionTile(
            initiallyExpanded: true,
            title: const Text('Facção'),
            subtitle: const Text('Dados candidatos separados do cliente'),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            children: [
              for (final field in [
                NamedExtractedField('Nome da facção', _order.workshop!.name),
                NamedExtractedField(
                  'Endereço da facção',
                  _order.workshop!.address,
                ),
                NamedExtractedField(
                  'Bairro da facção',
                  _order.workshop!.neighborhood,
                ),
                NamedExtractedField('CEP da facção', _order.workshop!.cep),
                NamedExtractedField('Cidade da facção', _order.workshop!.city),
                NamedExtractedField('UF da facção', _order.workshop!.state),
                NamedExtractedField(
                  'Telefone da facção',
                  _order.workshop!.phone,
                ),
              ])
                _fieldEditor(
                  key: 'party:${field.label}',
                  label: field.label,
                  field: field.field,
                  onChanged: (value) =>
                      _updateWorkshopField(field.label, value),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
      const SizedBox(height: 4),
      _serviceObservationsEditor(),
      const SizedBox(height: 12),
      Card(
        margin: EdgeInsets.zero,
        child: ExpansionTile(
          title: const Text('Detalhes identificados no documento'),
          subtitle: const Text('Observações, materiais e aviamentos'),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          children: [
            for (final field in [
              NamedExtractedField('Observaciones', _order.observations),
              NamedExtractedField('Materiales', _order.materials),
              NamedExtractedField('Avíos', _order.accessories),
            ])
              _fieldEditor(
                key: 'order:${field.label}',
                label: _portugueseLabel(field.label),
                field: field.field,
                multiline: true,
                onChanged: (value) => _updateField(field.label, value),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _clientTab() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      _sectionHeading(
        'Cliente',
        subtitle: 'Confira os dados disponíveis. Os campos são opcionais.',
      ),
      for (final field in [
        NamedExtractedField('Cliente', _order.client.name),
        NamedExtractedField('Teléfono', _order.client.phone),
        NamedExtractedField('Documento del cliente', _order.client.document),
      ])
        _fieldEditor(
          key: 'order:${field.label}',
          label: _portugueseLabel(field.label),
          field: field.field,
          onChanged: (value) => _updateField(field.label, value),
        ),
      Card(
        margin: EdgeInsets.zero,
        child: ExpansionTile(
          title: const Text('Endereço'),
          subtitle: const Text('Informações complementares do cliente'),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          children: [
            for (final field in [
              NamedExtractedField('Dirección', _order.client.address),
              NamedExtractedField('Ciudad', _order.client.city),
              NamedExtractedField(
                'Bairro',
                _order.client.neighborhood ?? ExtractedField<String>.notFound(),
              ),
              NamedExtractedField(
                'CEP',
                _order.client.cep ?? ExtractedField<String>.notFound(),
              ),
              NamedExtractedField(
                'Estado',
                _order.client.state ?? ExtractedField<String>.notFound(),
              ),
              NamedExtractedField(
                'Email',
                _order.client.email ?? ExtractedField<String>.notFound(),
              ),
            ])
              _fieldEditor(
                key: 'order:${field.label}',
                label: _portugueseLabel(field.label),
                field: field.field,
                onChanged: (value) => _updateField(field.label, value),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _productsTab() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          _sectionHeading(
            'Produtos e serviços',
            subtitle:
                '${_order.products.length} '
                '${_order.products.length == 1 ? 'item' : 'itens'}',
          ),
          FilledButton.tonalIcon(
            onPressed: _addProduct,
            icon: const Icon(Icons.add),
            label: const Text('Adicionar item'),
          ),
        ],
      ),
      if (_order.products.isEmpty)
        const Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Nenhum produto ou serviço foi reconhecido. Adicione um item para continuar.',
            ),
          ),
        ),
      for (var index = 0; index < _order.products.length; index++)
        _productEditor(index),
    ],
  );

  Widget _productEditor(int index) {
    final product = _order.products[index];
    final id = _productIds[index];
    final description = product.description.value?.trim();
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(radius: 16, child: Text('${index + 1}')),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        description?.isNotEmpty == true
                            ? description!
                            : 'Novo produto/serviço',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        'Produto/serviço ${index + 1}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Ações do item ${index + 1}',
                  onSelected: (action) {
                    if (action == 'duplicate') {
                      _duplicateProduct(index);
                    } else {
                      _confirmRemoveProduct(index);
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'duplicate',
                      child: ListTile(
                        leading: Icon(Icons.copy_outlined),
                        title: Text('Duplicar item'),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'remove',
                      child: ListTile(
                        leading: Icon(Icons.delete_outline),
                        title: Text('Remover item'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (product.possibleSubtotalMismatch)
              const _StatusMessage(
                text: 'Confira quantidade, preço unitário e subtotal.',
                isError: true,
              ),
            _fieldEditor(
              key: 'product:$id:Descripción',
              label: 'Produto ou serviço',
              field: product.description,
              onChanged: (value) =>
                  _updateProductField(index, 'Descripción', value),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _fieldEditor(
                    key: 'product:$id:Cantidad',
                    label: 'Quantidade',
                    field: product.quantity,
                    numeric: true,
                    onChanged: (value) =>
                        _updateProductField(index, 'Cantidad', value),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _fieldEditor(
                    key: 'product:$id:Precio unitario',
                    label: 'Preço unitário',
                    field: product.unitPrice,
                    numeric: true,
                    onChanged: (value) =>
                        _updateProductField(index, 'Precio unitario', value),
                  ),
                ),
              ],
            ),
            _fieldEditor(
              key: 'product:$id:Subtotal',
              label: 'Subtotal do item',
              field: product.subtotal,
              numeric: true,
              onChanged: (value) =>
                  _updateProductField(index, 'Subtotal', value),
            ),
            TextField(
              key: ValueKey('product:$id:serviceObservations'),
              controller: _controllerFor(
                'product:$id:serviceObservations',
                product.serviceObservations,
              ),
              onChanged: (value) => _updateProductObservations(index, value),
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Observações deste item',
                hintText: 'Detalhes específicos para este produto/serviço',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 4),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(top: 8),
              title: const Text('Mais detalhes'),
              children: [
                for (final (label, field) in [
                  ('Código', product.code),
                  ('Modelo', product.model),
                  ('Talla', product.size),
                  ('Color', product.color),
                  ('Unidad', product.unit),
                ])
                  _fieldEditor(
                    key: 'product:$id:$label',
                    label: _portugueseLabel(label),
                    field: field,
                    onChanged: (value) =>
                        _updateProductField(index, label, value),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _accessoriesTab() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      _sectionHeading(
        'Aviamentos e materiais',
        subtitle:
            'Itens identificados no documento. Não são convertidos em produtos.',
      ),
      _fieldEditor(
        key: 'order:Avíos',
        label: 'Aviamentos',
        field: _order.accessories,
        multiline: true,
        onChanged: (value) => _updateField('Avíos', value),
      ),
      _fieldEditor(
        key: 'order:Materiales',
        label: 'Materiais',
        field: _order.materials,
        multiline: true,
        onChanged: (value) => _updateField('Materiales', value),
      ),
      const Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Text(
            'Zíper, botões, elásticos, etiquetas, velcro, linha, forro, '
            'pate, cós e gola são mantidos separadamente dos itens facturáveis.',
          ),
        ),
      ),
    ],
  );

  Widget _totalsTab() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      _sectionHeading(
        'Totais da ordem',
        subtitle: 'Confira os valores reconhecidos e calculados.',
      ),
      if (_order.grossTotal != null)
        _fieldEditor(
          key: 'order:Total bruto',
          label: 'Total bruto',
          field: _order.grossTotal!,
          numeric: true,
          onChanged: (value) => _updateField('Total bruto', value),
        ),
      if (_order.otherCharges != null)
        _fieldEditor(
          key: 'order:Otros cargos',
          label: 'Outros cargos',
          field: _order.otherCharges!,
          numeric: true,
          onChanged: (value) => _updateField('Otros cargos', value),
        ),
      _fieldEditor(
        key: 'order:Subtotal general',
        label: 'Subtotal geral',
        field: _order.subtotal,
        numeric: true,
        onChanged: (value) => _updateField('Subtotal general', value),
      ),
      _fieldEditor(
        key: 'order:Descuento',
        label: 'Desconto',
        field: _order.discount,
        numeric: true,
        onChanged: (value) => _updateField('Descuento', value),
      ),
      _fieldEditor(
        key: 'order:Total líquido',
        label: 'Total líquido',
        field: _order.netTotal,
        numeric: true,
        onChanged: (value) => _updateField('Total líquido', value),
      ),
      if (_order.paidAmount != null)
        _fieldEditor(
          key: 'order:Valor pagado',
          label: 'Valor pago',
          field: _order.paidAmount!,
          numeric: true,
          onChanged: (value) => _updateField('Valor pagado', value),
        ),
      if (_order.pendingBalance != null)
        _fieldEditor(
          key: 'order:Saldo pendiente',
          label: 'Saldo pendente',
          field: _order.pendingBalance!,
          numeric: true,
          onChanged: (value) => _updateField('Saldo pendiente', value),
        ),
      Card(
        color: Theme.of(context).colorScheme.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(
                Icons.receipt_long_outlined,
                color: Theme.of(context).colorScheme.onPrimaryContainer,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Os valores calculados usam precisão decimal. '
                  'Valores ausentes não são estimados.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _serviceObservationsEditor() => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Observações gerais do serviço',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Instruções para a execução do serviço. Separadas das observações lidas pelo OCR.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('serviceObservations'),
            controller: _controllerFor(
              'serviceObservations',
              _order.serviceObservations,
            ),
            onChanged: (value) {
              setState(() {
                _order = _reviewService.updateServiceObservations(
                  _order,
                  value,
                );
                _reviewedOrder = null;
              });
            },
            minLines: 5,
            maxLines: 10,
            maxLength: OrderReviewService.serviceObservationsMaxLength,
            maxLengthEnforcement: MaxLengthEnforcement.enforced,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Instruções gerais',
              hintText:
                  'Ex.: reforçar costuras, conferir acabamentos ou usar linha de cor específica.',
              helperText: 'Opcional · máximo de 2.000 caracteres',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _documentStyleSelector() => DropdownButtonFormField<DocumentStyle>(
    initialValue: _documentStyle,
    decoration: const InputDecoration(
      labelText: 'Tipo de documento',
      border: OutlineInputBorder(),
    ),
    items: const [
      DropdownMenuItem(
        value: DocumentStyle.unknown,
        child: Text('Não especificado'),
      ),
      DropdownMenuItem(
        value: DocumentStyle.digitalOrPrinted,
        child: Text('Digital ou impresso'),
      ),
      DropdownMenuItem(
        value: DocumentStyle.handwritten,
        child: Text('Manuscrito'),
      ),
      DropdownMenuItem(value: DocumentStyle.mixed, child: Text('Misto')),
    ],
    onChanged: (style) {
      if (style == null) return;
      setState(() {
        _documentStyle = style;
        _order = _order.withDocumentStyle(style);
        _reviewedOrder = null;
      });
    },
  );

  Widget _fieldEditor({
    required String key,
    required String label,
    required ExtractedField<String> field,
    required ValueChanged<String> onChanged,
    bool numeric = false,
    bool multiline = false,
  }) {
    final isManual =
        field.source == ExtractedValueSource.manual && field.value != null;
    final isCalculated =
        field.source == ExtractedValueSource.calculated && field.value != null;
    final notFound = field.status == RecognitionStatus.notFound;
    final needsReview =
        field.status == RecognitionStatus.uncertain ||
        (field.source == ExtractedValueSource.ocr &&
            field.requiresReview &&
            field.status == RecognitionStatus.recognized);
    final status = isManual
        ? 'Manual'
        : isCalculated
        ? 'Calculado'
        : notFound
        ? 'Não encontrado · opcional'
        : needsReview
        ? 'Revisar'
        : 'Reconhecido';
    final colorScheme = Theme.of(context).colorScheme;
    final statusColor = needsReview
        ? colorScheme.tertiary
        : notFound
        ? colorScheme.onSurfaceVariant
        : colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        key: ValueKey(key),
        controller: _controllerFor(key, field.value),
        onChanged: onChanged,
        keyboardType: numeric
            ? const TextInputType.numberWithOptions(decimal: true)
            : multiline
            ? TextInputType.multiline
            : TextInputType.text,
        minLines: multiline ? 2 : 1,
        maxLines: multiline ? 4 : 1,
        decoration: InputDecoration(
          labelText: label,
          helperText: status,
          helperStyle: TextStyle(color: statusColor),
          filled: needsReview,
          fillColor: needsReview
              ? colorScheme.tertiaryContainer.withValues(alpha: 0.4)
              : null,
          border: const OutlineInputBorder(),
          suffixIcon: Icon(
            isManual
                ? Icons.edit_outlined
                : isCalculated
                ? Icons.calculate_outlined
                : notFound
                ? Icons.info_outline
                : needsReview
                ? Icons.warning_amber_rounded
                : Icons.check_circle_outline,
            color: statusColor,
            semanticLabel: status,
          ),
        ),
      ),
    );
  }

  String _portugueseLabel(String label) => switch (label) {
    'Número de orden' => 'Número da ordem',
    'Referencia adicional' => 'Referência adicional',
    'Entrega al cliente' => 'Entrega ao cliente',
    'Cantidad total de piezas' => 'Quantidade total de peças',
    'Fecha de emisión' => 'Data de emissão',
    'Fecha de entrega' => 'Data de entrega',
    'Observaciones' => 'Observações',
    'Avíos' => 'Aviamentos',
    'Cliente' => 'Nome do cliente',
    'Documento del cliente' => 'CPF/CNPJ',
    'Teléfono' => 'Telefone',
    'Dirección' => 'Endereço',
    'Código' => 'Código',
    'Descripción' => 'Descrição',
    'Talla' => 'Tamanho',
    'Cantidad' => 'Quantidade',
    'Precio unitario' => 'Preço unitário',
    'Subtotal general' => 'Subtotal geral',
    'Descuento' => 'Desconto',
    'Total líquido' => 'Total líquido',
    _ => label,
  };
}

class _ReviewStatusChip extends StatelessWidget {
  const _ReviewStatusChip({required this.fieldsToReview});

  final int fieldsToReview;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final needsReview = fieldsToReview > 0;
    return Semantics(
      label: needsReview
          ? '$fieldsToReview campos sinalizados para conferência'
          : 'Nenhum campo sinalizado para conferência',
      child: Chip(
        avatar: Icon(
          needsReview ? Icons.visibility_outlined : Icons.check,
          size: 18,
        ),
        label: Text(
          needsReview ? '$fieldsToReview para conferir' : 'Em revisão',
        ),
        backgroundColor: needsReview
            ? colorScheme.tertiaryContainer
            : colorScheme.secondaryContainer,
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}

class _ValidationBanner extends StatelessWidget {
  const _ValidationBanner({
    required this.validation,
    required this.ocrWarnings,
  });

  final OrderReviewValidation validation;
  final List<String> ocrWarnings;

  @override
  Widget build(BuildContext context) {
    final messages = <String>{
      ...validation.errors,
      ...validation.warnings,
      ...ocrWarnings,
    }.toList();
    final title = validation.errors.isNotEmpty
        ? '${validation.errors.length} erro(s) de validação'
        : '${messages.length} aviso(s) para conferir';
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      color: validation.errors.isNotEmpty
          ? Theme.of(context).colorScheme.errorContainer
          : Theme.of(context).colorScheme.tertiaryContainer,
      child: ExpansionTile(
        initiallyExpanded: validation.errors.isNotEmpty,
        leading: Icon(
          validation.errors.isNotEmpty
              ? Icons.error_outline
              : Icons.info_outline,
        ),
        title: Text(title),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          for (final message in messages)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(message),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatusMessage extends StatelessWidget {
  const _StatusMessage({required this.text, this.isError = false});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(
      text,
      style: TextStyle(
        color: isError ? Theme.of(context).colorScheme.error : null,
      ),
    ),
  );
}
