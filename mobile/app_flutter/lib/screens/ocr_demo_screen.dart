import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../models/ocr_models.dart';
import '../features/auth/presentation/controllers/session_controller.dart';
import '../services/document_image_service.dart';
import '../services/ocr_service.dart';
import '../services/order_interpreter.dart';
import 'order_review_screen.dart';

class OcrDemoScreen extends StatefulWidget {
  const OcrDemoScreen({super.key, this.sessionController});

  final SessionController? sessionController;

  @override
  State<OcrDemoScreen> createState() => _OcrDemoScreenState();
}

class _OcrDemoScreenState extends State<OcrDemoScreen> {
  final _imageService = DocumentImageService();
  final _ocrService = OcrService();
  final _interpreter = const OrderInterpreter();
  final _controllers = <String, TextEditingController>{};

  File? _selectedImage;
  File? _originalImage;
  OcrResult? _ocrResult;
  ExtractedOrder? _order;
  DocumentStyle _documentStyle = DocumentStyle.unknown;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    unawaited(_ocrService.close());
    super.dispose();
  }

  TextEditingController _controllerFor(String key, String? initialValue) =>
      _controllers.putIfAbsent(
        key,
        () => TextEditingController(text: initialValue ?? ''),
      );

  void _clearControllers() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _controllers.clear();
  }

  Future<void> _selectImage(Future<File?> Function() select) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final image = await select();
      if (!mounted || image == null) return;
      setState(() {
        _clearControllers();
        _originalImage = image;
        _selectedImage = image;
        _ocrResult = null;
        _order = null;
      });
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cropImage() async {
    final image = _selectedImage;
    if (image == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final cropped = await _imageService.crop(image);
      if (!mounted || cropped == null) return;
      setState(() {
        _clearControllers();
        _selectedImage = cropped;
        _ocrResult = null;
        _order = null;
      });
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _recognize() async {
    final image = _selectedImage;
    if (image == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await _ocrService.recognize(image);
      if (!mounted) return;
      setState(() {
        _clearControllers();
        _ocrResult = result;
        _order = _interpreter.interpret(result, documentStyle: _documentStyle);
      });
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (context) => OrderReviewScreen(
            order: _order!,
            ocrResult: result,
            originalImage: _originalImage,
          ),
        ),
      );
      if (!mounted) return;
      setState(() {
        _clearControllers();
        _ocrResult = null;
        _order = null;
      });
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _changeDocumentStyle(DocumentStyle? style) {
    if (style == null) return;
    setState(() {
      _documentStyle = style;
      _order = _order?.withDocumentStyle(style);
    });
  }

  void _updateManualField(String label, String value) {
    final order = _order;
    if (order == null) return;
    setState(() => _order = order.withManualField(label, value));
  }

  void _updateManualProduct(int index, String label, String value) {
    final order = _order;
    if (order == null || index >= order.products.length) return;
    final products = [...order.products];
    products[index] = products[index].withManualField(label, value);
    setState(() => _order = order.copyWith(products: products));
  }

  void _addProduct() {
    final order = _order;
    if (order == null) return;
    final product = ExtractedProduct(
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
    setState(
      () => _order = order.copyWith(products: [...order.products, product]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final result = _ocrResult;
    final order = _order;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Prueba de reconocimiento OCR'),
        actions: [
          if (widget.sessionController != null)
            IconButton(
              tooltip: 'Sair',
              onPressed: () => _confirmLogout(context),
              icon: const Icon(Icons.logout),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Procesamiento local en el dispositivo. El documento original no se modifica.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _busy
                    ? null
                    : () => _selectImage(_imageService.takePhoto),
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Fotografiar'),
              ),
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => _selectImage(_imageService.pickFromGallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Galería'),
              ),
              if (_selectedImage != null)
                OutlinedButton.icon(
                  onPressed: _busy ? null : _cropImage,
                  icon: const Icon(Icons.crop),
                  label: const Text('Recortar'),
                ),
            ],
          ),
          if (_selectedImage != null) ...[
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(
                _selectedImage!,
                height: 240,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const SizedBox(
                  height: 120,
                  child: Center(child: Text('No se pudo mostrar la imagen.')),
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : _recognize,
              icon: const Icon(Icons.document_scanner_outlined),
              label: const Text('Ejecutar OCR'),
            ),
          ],
          if (_busy) ...[
            const SizedBox(height: 20),
            const Center(child: CircularProgressIndicator()),
          ],
          if (_error != null) ...[
            const SizedBox(height: 16),
            _MessageCard(message: _error!, isError: true),
          ],
          if (result != null) ...[
            const SizedBox(height: 24),
            _sectionTitle(context, 'Resultado OCR'),
            _MessageCard(
              message: result.status == OcrStatus.illegible
                  ? 'No se reconoció texto. Prueba con mejor iluminación, enfoque o recorte.'
                  : 'Imagen procesada: ${result.imageWidth} × ${result.imageHeight} px',
              isError: result.status == OcrStatus.illegible,
            ),
            const SizedBox(height: 8),
            _TextResultCard(text: result.text),
            const SizedBox(height: 16),
            _sectionTitle(
              context,
              'Bloques detectados (${result.blocks.length})',
            ),
            if (result.blocks.isEmpty)
              const _MessageCard(message: 'No se detectaron bloques de texto.')
            else
              ...result.blocks.asMap().entries.map(
                (entry) => _BlockCard(index: entry.key + 1, block: entry.value),
              ),
            const SizedBox(height: 16),
            _sectionTitle(context, 'Interpretación flexible'),
            DropdownButtonFormField<DocumentStyle>(
              initialValue: _documentStyle,
              decoration: const InputDecoration(
                labelText: 'Tipo de documento (selección manual)',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(
                  value: DocumentStyle.unknown,
                  child: Text('No especificado'),
                ),
                DropdownMenuItem(
                  value: DocumentStyle.digitalOrPrinted,
                  child: Text('Digital o impreso'),
                ),
                DropdownMenuItem(
                  value: DocumentStyle.handwritten,
                  child: Text('Manuscrito'),
                ),
                DropdownMenuItem(
                  value: DocumentStyle.mixed,
                  child: Text('Mixto'),
                ),
              ],
              onChanged: _changeDocumentStyle,
            ),
            if (order != null) ...[
              const SizedBox(height: 12),
              if (order.warnings.isNotEmpty)
                ...order.warnings.map(
                  (warning) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _MessageCard(message: warning, isError: true),
                  ),
                ),
              ...order.fields.map((field) {
                final controller = _controllerFor(
                  field.label,
                  field.field.value,
                );
                return _ExtractedFieldTile(
                  label: field.label,
                  field: field.field,
                  controller: controller,
                  onChanged: (value) => _updateManualField(field.label, value),
                );
              }),
              const SizedBox(height: 8),
              _sectionTitle(
                context,
                'Productos detectados (${order.products.length})',
              ),
              OutlinedButton.icon(
                onPressed: _addProduct,
                icon: const Icon(Icons.add),
                label: const Text('Agregar producto manualmente'),
              ),
              if (order.products.isEmpty)
                const _MessageCard(
                  message:
                      'No se identificaron filas de productos con suficiente claridad.',
                )
              else
                ...order.products.asMap().entries.map(
                  (entry) => _ProductCard(
                    index: entry.key + 1,
                    product: entry.value,
                    controllerFor: (key, value) =>
                        _controllerFor('product-${entry.key}-$key', value),
                    onChanged: (label, value) =>
                        _updateManualProduct(entry.key, label, value),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sair da conta?'),
        content: const Text('Você precisará entrar novamente para continuar.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sair'),
          ),
        ],
      ),
    );
    if (shouldLogout == true) {
      await widget.sessionController?.logout();
    }
  }

  Widget _sectionTitle(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(title, style: Theme.of(context).textTheme.titleMedium),
  );
}

class _TextResultCard extends StatelessWidget {
  const _TextResultCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: SelectableText(text.isEmpty ? 'Sin texto reconocido.' : text),
    ),
  );
}

class _BlockCard extends StatelessWidget {
  const _BlockCard({required this.index, required this.block});

  final int index;
  final OcrBlock block;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: CircleAvatar(child: Text('$index')),
      title: Text(block.text),
      subtitle: Text(
        'Posición: x ${block.boundingBox.left.toStringAsFixed(0)}, '
        'y ${block.boundingBox.top.toStringAsFixed(0)} · '
        '${block.boundingBox.width.toStringAsFixed(0)} × '
        '${block.boundingBox.height.toStringAsFixed(0)} px · '
        '${block.lines.length} líneas',
      ),
    ),
  );
}

class _ExtractedFieldTile extends StatelessWidget {
  const _ExtractedFieldTile({
    required this.label,
    required this.field,
    required this.controller,
    required this.onChanged,
  });

  final String label;
  final ExtractedField<String> field;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: _ManualFieldInput(
        key: ValueKey(label),
        label: label,
        field: field,
        controller: controller,
        onChanged: onChanged,
      ),
    ),
  );
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.index,
    required this.product,
    required this.controllerFor,
    required this.onChanged,
  });

  final int index;
  final ExtractedProduct product;
  final TextEditingController Function(String, String?) controllerFor;
  final void Function(String, String) onChanged;

  @override
  Widget build(BuildContext context) {
    final fields = <(String, ExtractedField<String>)>[
      ('Código', product.code),
      ('Descripción', product.description),
      ('Modelo', product.model),
      ('Talla', product.size),
      ('Color', product.color),
      ('Unidad', product.unit),
      ('Cantidad', product.quantity),
      ('Precio unitario', product.unitPrice),
      ('Subtotal', product.subtotal),
    ];
    return Card(
      color: product.possibleSubtotalMismatch
          ? Theme.of(context).colorScheme.errorContainer
          : null,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Producto $index',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            if (product.possibleSubtotalMismatch)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Revisa la cantidad, el precio y el subtotal reconocidos.',
                ),
              ),
            for (final (label, field) in fields)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _ManualFieldInput(
                  key: ValueKey('product-$index-$label'),
                  label: label,
                  field: field,
                  controller: controllerFor(label, field.value),
                  onChanged: (value) => onChanged(label, value),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ManualFieldInput extends StatelessWidget {
  const _ManualFieldInput({
    super.key,
    required this.label,
    required this.field,
    required this.controller,
    required this.onChanged,
  });

  final String label;
  final ExtractedField<String> field;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final needsReview =
        field.requiresReview || field.status != RecognitionStatus.recognized;
    final helperText =
        field.source == ExtractedValueSource.manual &&
            field.status == RecognitionStatus.recognized
        ? 'Completado manualmente'
        : needsReview
        ? 'Revisar o completar'
        : 'Reconocido por OCR';
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText,
        border: const OutlineInputBorder(),
        suffixIcon: Icon(
          field.source == ExtractedValueSource.manual &&
                  field.status == RecognitionStatus.recognized
              ? Icons.edit_outlined
              : needsReview
              ? Icons.warning_amber_rounded
              : Icons.check_circle_outline,
          color: needsReview
              ? Theme.of(context).colorScheme.error
              : Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) => Card(
    color: isError ? Theme.of(context).colorScheme.errorContainer : null,
    child: Padding(padding: const EdgeInsets.all(12), child: Text(message)),
  );
}
