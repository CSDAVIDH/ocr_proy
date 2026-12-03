import 'package:flutter/material.dart';

import '../models/cadastros_models.dart';
import '../shared/widgets/cadastro_widgets.dart';

class CadastroFuncionarioScreen extends StatefulWidget {
  const CadastroFuncionarioScreen({super.key, this.employee});

  final EmployeeRecord? employee;

  @override
  State<CadastroFuncionarioScreen> createState() =>
      _CadastroFuncionarioScreenState();
}

class _CadastroFuncionarioScreenState extends State<CadastroFuncionarioScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _cpf = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  final _observations = TextEditingController();
  final _customSpecialty = TextEditingController();

  String _linkType = 'Funcionário';
  String _mainSpecialty = 'Costureiro(a)';
  final Set<String> _specialties = {'Costureiro(a)'};
  bool _active = true;
  DateTime? _entryDate;

  static const _initialSpecialties = [
    'Retista',
    'Overloquista',
    'Galonerista',
    'Estampador',
    'Sukiador',
    'Costureiro(a)',
    'Cortador(a)',
    'Revisor(a) de peças',
    'Passador(a)',
    'Acabamento',
  ];
  final Set<String> _availableSpecialties = Set<String>.from(
    _initialSpecialties,
  );

  @override
  void initState() {
    super.initState();
    final employee = widget.employee;
    if (employee != null) {
      _name.text = employee.name;
      _phone.text = employee.phone;
      _linkType = employee.linkType;
      _mainSpecialty = employee.mainSpecialty;
      _specialties
        ..clear()
        ..addAll(employee.specialties);
      _availableSpecialties.addAll(employee.specialties);
      _active = employee.active;
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _cpf,
      _phone,
      _email,
      _address,
      _observations,
      _customSpecialty,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickEntryDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _entryDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (date != null) setState(() => _entryDate = date);
  }

  void _toggleSpecialty(String specialty) {
    setState(() {
      if (_specialties.contains(specialty)) {
        if (_specialties.length == 1) return;
        _specialties.remove(specialty);
        if (_mainSpecialty == specialty) {
          _mainSpecialty = _specialties.first;
        }
      } else {
        _specialties.add(specialty);
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.employee == null ? 'Novo funcionário' : 'Editar funcionário',
      ),
    ),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionHeader(
            title: 'Dados pessoais',
            subtitle:
                'Os dados profissionais não funcionam como conta de acesso.',
          ),
          FormCard(
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircleAvatar(
                      radius: 42,
                      child: Icon(Icons.person_outline, size: 38),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () {},
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: const Text('Selecionar foto'),
                    ),
                  ],
                ),
                SizedBox(
                  width: 280,
                  child: TextFormField(
                    key: const ValueKey('employeeName'),
                    controller: _name,
                    decoration: const InputDecoration(
                      labelText: 'Nome completo',
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Informe o nome completo.'
                        : null,
                  ),
                ),
                SizedBox(
                  width: 180,
                  child: TextFormField(
                    key: const ValueKey('employeeCpf'),
                    controller: _cpf,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'CPF (opcional)',
                    ),
                  ),
                ),
                SizedBox(
                  width: 220,
                  child: TextFormField(
                    key: const ValueKey('employeePhone'),
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Telefone / WhatsApp',
                    ),
                    validator: (value) =>
                        value == null ||
                            value.replaceAll(RegExp(r'\D'), '').length < 10
                        ? 'Informe um telefone válido.'
                        : null,
                  ),
                ),
                SizedBox(
                  width: 260,
                  child: TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'E-mail (opcional)',
                    ),
                  ),
                ),
                SizedBox(
                  width: 320,
                  child: TextFormField(
                    controller: _address,
                    decoration: const InputDecoration(
                      labelText: 'Endereço (opcional)',
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(
            title: 'Informações profissionais',
            subtitle:
                'Especialidades profissionais são diferentes de cargos ou permissões.',
          ),
          FormCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: 220,
                      child: DropdownButtonFormField<String>(
                        initialValue: _linkType,
                        decoration: const InputDecoration(
                          labelText: 'Tipo de vínculo',
                        ),
                        items: const ['Funcionário', 'Parceiro', 'Freelancer']
                            .map(
                              (value) => DropdownMenuItem(
                                value: value,
                                child: Text(value),
                              ),
                            )
                            .toList(),
                        onChanged: (value) =>
                            setState(() => _linkType = value ?? _linkType),
                      ),
                    ),
                    SizedBox(
                      width: 220,
                      child: OutlinedButton.icon(
                        onPressed: _pickEntryDate,
                        icon: const Icon(Icons.calendar_today_outlined),
                        label: Text(
                          _entryDate == null
                              ? 'Data de entrada'
                              : '${_entryDate!.day.toString().padLeft(2, '0')}/'
                                    '${_entryDate!.month.toString().padLeft(2, '0')}/'
                                    '${_entryDate!.year}',
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 220,
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Ativo'),
                        value: _active,
                        onChanged: (value) => setState(() => _active = value),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Especialidade principal',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _specialties.contains(_mainSpecialty)
                      ? _mainSpecialty
                      : _specialties.first,
                  decoration: const InputDecoration(
                    labelText: 'Especialidade principal',
                  ),
                  items: _specialties
                      .map(
                        (value) =>
                            DropdownMenuItem(value: value, child: Text(value)),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setState(() => _mainSpecialty = value ?? _mainSpecialty),
                ),
                const SizedBox(height: 16),
                Text(
                  'Especialidades adicionais',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final specialty in _availableSpecialties)
                      FilterChip(
                        key: ValueKey('specialty:$specialty'),
                        label: Text(specialty),
                        selected: _specialties.contains(specialty),
                        onSelected: (_) => _toggleSpecialty(specialty),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('customSpecialty'),
                        controller: _customSpecialty,
                        decoration: const InputDecoration(
                          labelText: 'Nova especialidade personalizada',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Adicionar especialidade',
                      onPressed: () {
                        final value = _customSpecialty.text.trim();
                        if (value.isEmpty) return;
                        setState(() {
                          _availableSpecialties.add(value);
                          _specialties.add(value);
                          _customSpecialty.clear();
                        });
                      },
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _observations,
                  minLines: 3,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: 'Observações',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: PrimaryActionButton(
              label: 'Salvar funcionário',
              onPressed: () {
                if (_formKey.currentState?.validate() == true) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Funcionário preparado localmente; não foi enviado ao backend.',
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
}
