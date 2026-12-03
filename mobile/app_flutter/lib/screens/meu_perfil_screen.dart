import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../shared/widgets/cadastro_widgets.dart';

class MeuPerfilScreen extends StatefulWidget {
  const MeuPerfilScreen({super.key});

  @override
  State<MeuPerfilScreen> createState() => _MeuPerfilScreenState();
}

class _MeuPerfilScreenState extends State<MeuPerfilScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController(text: 'Maria Silva');
  final _phone = TextEditingController(text: '(34) 99999-0000');
  final _email = TextEditingController(text: 'maria@atlelier.com');
  final _workshop = TextEditingController(text: 'Ateliê Aurora');
  final _cnpj = TextEditingController();
  final _commercialPhone = TextEditingController(text: '(34) 3219-7748');
  final _cep = TextEditingController(text: '38410-510');
  final _address = TextEditingController(text: 'Rua Paschoal Bruno');
  final _number = TextEditingController();
  final _complement = TextEditingController();
  final _neighborhood = TextEditingController(text: 'Santa Luzia');
  final _city = TextEditingController(text: 'Uberlândia');
  final _state = TextEditingController(text: 'MG');
  Uint8List? _profileImage;
  Uint8List? _logoImage;

  @override
  void dispose() {
    for (final controller in [
      _name,
      _phone,
      _email,
      _workshop,
      _cnpj,
      _commercialPhone,
      _cep,
      _address,
      _number,
      _complement,
      _neighborhood,
      _city,
      _state,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImage(bool profile) async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    setState(() => profile ? _profileImage = bytes : _logoImage = bytes);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Meu perfil')),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionHeader(
            title: 'Dados pessoais',
            subtitle: 'Informações usadas em seu perfil.',
          ),
          FormCard(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final narrow = constraints.maxWidth < 620;
                final fields = [
                  TextFormField(
                    key: const ValueKey('profileName'),
                    controller: _name,
                    decoration: const InputDecoration(
                      labelText: 'Nome completo',
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Informe o nome completo.'
                        : null,
                  ),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Telefone / WhatsApp',
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Informe o telefone.'
                        : null,
                  ),
                  TextFormField(
                    controller: _email,
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: 'E-mail',
                      helperText:
                          'O e-mail de autenticação só pode ser alterado pelo fluxo seguro.',
                    ),
                  ),
                ];
                return narrow
                    ? Column(
                        children: [
                          _AvatarPicker(
                            image: _profileImage,
                            label: 'Foto de perfil',
                            onPressed: () => _pickImage(true),
                          ),
                          const SizedBox(height: 16),
                          ...fields.map(
                            (field) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: field,
                            ),
                          ),
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _AvatarPicker(
                            image: _profileImage,
                            label: 'Foto de perfil',
                            onPressed: () => _pickImage(true),
                          ),
                          const SizedBox(width: 20),
                          Expanded(
                            child: Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                SizedBox(width: 260, child: fields[0]),
                                SizedBox(width: 220, child: fields[1]),
                                SizedBox(width: 260, child: fields[2]),
                              ],
                            ),
                          ),
                        ],
                      );
              },
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(
            title: 'Dados do ateliê',
            subtitle: 'Configure as informações que aparecerão nos cadastros.',
          ),
          FormCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _AvatarPicker(
                  image: _logoImage,
                  label: 'Logotipo',
                  onPressed: () => _pickImage(false),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: 280,
                      child: TextFormField(
                        key: const ValueKey('workshopName'),
                        controller: _workshop,
                        decoration: const InputDecoration(
                          labelText: 'Nome do ateliê',
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Informe o nome do ateliê.'
                            : null,
                      ),
                    ),
                    SizedBox(
                      width: 220,
                      child: TextFormField(
                        controller: _cnpj,
                        decoration: const InputDecoration(
                          labelText: 'CNPJ (opcional)',
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    SizedBox(
                      width: 220,
                      child: TextFormField(
                        controller: _commercialPhone,
                        decoration: const InputDecoration(
                          labelText: 'Telefone comercial',
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 150,
                      child: TextFormField(
                        key: const ValueKey('profileCep'),
                        controller: _cep,
                        decoration: const InputDecoration(labelText: 'CEP'),
                      ),
                    ),
                    SizedBox(
                      width: 300,
                      child: TextFormField(
                        controller: _address,
                        decoration: const InputDecoration(
                          labelText: 'Endereço',
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 100,
                      child: TextFormField(
                        controller: _number,
                        decoration: const InputDecoration(labelText: 'Número'),
                      ),
                    ),
                    SizedBox(
                      width: 220,
                      child: TextFormField(
                        controller: _complement,
                        decoration: const InputDecoration(
                          labelText: 'Complemento',
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 220,
                      child: TextFormField(
                        controller: _neighborhood,
                        decoration: const InputDecoration(labelText: 'Bairro'),
                      ),
                    ),
                    SizedBox(
                      width: 220,
                      child: TextFormField(
                        controller: _city,
                        decoration: const InputDecoration(labelText: 'Cidade'),
                      ),
                    ),
                    SizedBox(
                      width: 100,
                      child: TextFormField(
                        controller: _state,
                        decoration: const InputDecoration(labelText: 'UF'),
                        textCapitalization: TextCapitalization.characters,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: PrimaryActionButton(
              label: 'Salvar alterações',
              onPressed: () {
                if (_formKey.currentState?.validate() == true) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Alterações prontas para integração com o backend.',
                      ),
                    ),
                  );
                }
              },
            ),
          ),
        ],
      ),
    ),
  );
}

class _AvatarPicker extends StatelessWidget {
  const _AvatarPicker({
    required this.image,
    required this.label,
    required this.onPressed,
  });

  final Uint8List? image;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      CircleAvatar(
        radius: 42,
        backgroundImage: image == null ? null : MemoryImage(image!),
        child: image == null
            ? const Icon(Icons.storefront_outlined, size: 36)
            : null,
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.photo_camera_outlined),
        label: Text(label),
      ),
    ],
  );
}
