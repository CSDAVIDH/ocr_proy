import 'package:flutter/material.dart';

import '../models/cadastros_models.dart';
import '../shared/widgets/cadastro_widgets.dart';

class CadastroClienteScreen extends StatefulWidget {
  const CadastroClienteScreen({super.key, this.client});

  final ClientRecord? client;

  @override
  State<CadastroClienteScreen> createState() => _CadastroClienteScreenState();
}

class _CadastroClienteScreenState extends State<CadastroClienteScreen> {
  final _formKey = GlobalKey<FormState>();
  String _type = 'Pessoa física';
  final _name = TextEditingController();
  final _document = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _cep = TextEditingController();
  final _address = TextEditingController();
  final _number = TextEditingController();
  final _complement = TextEditingController();
  final _neighborhood = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _observations = TextEditingController();
  final _fantasyName = TextEditingController();
  final _responsibleName = TextEditingController();
  bool _active = true;

  @override
  void initState() {
    super.initState();
    final client = widget.client;
    if (client != null) {
      _type = client.type;
      _name.text = client.name;
      _document.text = client.document ?? '';
      _phone.text = client.phone;
      _active = client.active;
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _document,
      _phone,
      _email,
      _cep,
      _address,
      _number,
      _complement,
      _neighborhood,
      _city,
      _state,
      _observations,
      _fantasyName,
      _responsibleName,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _required(String? value, String message) =>
      value == null || value.trim().isEmpty ? message : null;

  String? _validateDocument(String? value) {
    final digits = value?.replaceAll(RegExp(r'\D'), '') ?? '';
    final expected = _type == 'Pessoa física' ? 11 : 14;
    if (digits.isEmpty) return 'Informe o documento.';
    if (digits.length != expected) {
      return _type == 'Pessoa física'
          ? 'CPF deve conter 11 dígitos.'
          : 'CNPJ deve conter 14 dígitos.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.client == null ? 'Novo cliente' : 'Editar cliente'),
    ),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionHeader(
            title: 'Tipo de cliente',
            subtitle: 'Os campos serão adaptados ao tipo selecionado.',
          ),
          FormCard(
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'Pessoa física',
                  label: Text('Pessoa física'),
                  icon: Icon(Icons.person_outline),
                ),
                ButtonSegment(
                  value: 'Pessoa jurídica',
                  label: Text('Pessoa jurídica'),
                  icon: Icon(Icons.business_outlined),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (value) =>
                  setState(() => _type = value.first),
            ),
          ),
          const SizedBox(height: 20),
          SectionHeader(
            title: _type == 'Pessoa física'
                ? 'Dados da pessoa'
                : 'Dados da empresa',
          ),
          FormCard(
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _field(
                  key: const ValueKey('clientName'),
                  controller: _name,
                  label: _type == 'Pessoa física'
                      ? 'Nome completo'
                      : 'Razão social',
                  width: 300,
                  validator: (value) => _required(
                    value,
                    _type == 'Pessoa física'
                        ? 'Informe o nome.'
                        : 'Informe a razão social.',
                  ),
                ),
                if (_type == 'Pessoa jurídica')
                  _field(
                    controller: _fantasyName,
                    label: 'Nome fantasia',
                    width: 260,
                    validator: (value) =>
                        _required(value, 'Informe o nome fantasia.'),
                  ),
                _field(
                  key: const ValueKey('clientDocument'),
                  controller: _document,
                  label: _type == 'Pessoa física' ? 'CPF' : 'CNPJ',
                  width: 220,
                  validator: _validateDocument,
                  keyboardType: TextInputType.number,
                ),
                if (_type == 'Pessoa jurídica')
                  _field(
                    key: const ValueKey('clientResponsible'),
                    controller: _responsibleName,
                    label: 'Nome do responsável',
                    width: 260,
                  ),
                _field(
                  key: const ValueKey('clientPhone'),
                  controller: _phone,
                  label: 'Telefone / WhatsApp',
                  width: 220,
                  keyboardType: TextInputType.phone,
                  validator: (value) =>
                      value == null ||
                          value.replaceAll(RegExp(r'\D'), '').length < 10
                      ? 'Informe um telefone válido.'
                      : null,
                ),
                _field(
                  controller: _email,
                  label: 'E-mail',
                  width: 260,
                  keyboardType: TextInputType.emailAddress,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(title: 'Endereço'),
          FormCard(
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _field(
                  key: const ValueKey('clientCep'),
                  controller: _cep,
                  label: 'CEP',
                  width: 150,
                  keyboardType: TextInputType.number,
                ),
                _field(
                  key: const ValueKey('clientAddress'),
                  controller: _address,
                  label: 'Endereço',
                  width: 300,
                ),
                _field(controller: _number, label: 'Número', width: 100),
                _field(
                  controller: _complement,
                  label: 'Complemento',
                  width: 220,
                ),
                _field(controller: _neighborhood, label: 'Bairro', width: 220),
                _field(controller: _city, label: 'Cidade', width: 220),
                _field(controller: _state, label: 'Estado', width: 100),
                SizedBox(
                  width: 520,
                  child: TextFormField(
                    controller: _observations,
                    minLines: 3,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'Observações',
                      alignLabelWithHint: true,
                    ),
                  ),
                ),
                SizedBox(
                  width: 220,
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Cliente ativo'),
                    value: _active,
                    onChanged: (value) => setState(() => _active = value),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: PrimaryActionButton(
              label: 'Salvar cliente',
              onPressed: () {
                if (_formKey.currentState?.validate() == true) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Cliente preparado localmente; não foi enviado ao backend.',
                      ),
                    ),
                  );
                  Navigator.of(context).pop();
                }
              },
            ),
          ),
        ],
      ),
    ),
  );

  Widget _field({
    Key? key,
    required TextEditingController controller,
    required String label,
    required double width,
    FormFieldValidator<String>? validator,
    TextInputType? keyboardType,
  }) => SizedBox(
    key: key,
    width: width,
    child: TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      decoration: InputDecoration(labelText: label),
    ),
  );
}
