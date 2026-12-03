import 'package:flutter/material.dart';

import '../models/cadastros_models.dart';
import '../shared/widgets/cadastro_widgets.dart';
import 'cadastro_funcionario_screen.dart';
import 'detalhes_funcionario_screen.dart';

class FuncionariosScreen extends StatefulWidget {
  const FuncionariosScreen({super.key});

  @override
  State<FuncionariosScreen> createState() => _FuncionariosScreenState();
}

class _FuncionariosScreenState extends State<FuncionariosScreen> {
  final _search = TextEditingController();
  String _filter = 'Todos';
  final _employees = const [
    EmployeeRecord(
      id: '1',
      name: 'João Pereira',
      phone: '(34) 98888-1010',
      mainSpecialty: 'Costureiro(a)',
      specialties: ['Costureiro(a)', 'Acabamento', 'Revisor(a) de peças'],
      active: true,
    ),
    EmployeeRecord(
      id: '2',
      name: 'Marina Costa',
      phone: '(34) 97777-2020',
      mainSpecialty: 'Cortador(a)',
      specialties: ['Cortador(a)', 'Galonerista'],
      active: true,
    ),
    EmployeeRecord(
      id: '3',
      name: 'Carlos Lima',
      phone: '(34) 96666-3030',
      mainSpecialty: 'Revisor(a) de peças',
      specialties: ['Revisor(a) de peças'],
      active: false,
      linkType: 'Freelancer',
    ),
  ];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openCadastro([EmployeeRecord? employee]) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CadastroFuncionarioScreen(employee: employee),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.toLowerCase();
    final filtered = _employees.where((employee) {
      final matchesSearch =
          employee.name.toLowerCase().contains(query) ||
          employee.mainSpecialty.toLowerCase().contains(query);
      final matchesFilter =
          _filter == 'Todos' ||
          (_filter == 'Ativos' && employee.active) ||
          (_filter == 'Inativos' && !employee.active);
      return matchesSearch && matchesFilter;
    }).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Funcionários'),
        actions: [
          IconButton(
            tooltip: 'Novo funcionário',
            onPressed: () => _openCadastro(),
            icon: const Icon(Icons.person_add_alt_1),
          ),
        ],
      ),
      floatingActionButton: FilledButton.icon(
        onPressed: () => _openCadastro(),
        icon: const Icon(Icons.add),
        label: const Text('Novo funcionário'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 280,
                  child: TextField(
                    key: const ValueKey('employeeSearch'),
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Buscar funcionário',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                ),
                for (final filter in ['Todos', 'Ativos', 'Inativos'])
                  ChoiceChip(
                    label: Text(filter),
                    selected: _filter == filter,
                    onSelected: (_) => setState(() => _filter = filter),
                  ),
              ],
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? EmptyCadastros(
                    title: 'Nenhum funcionário encontrado',
                    message: 'Cadastre um profissional ou ajuste os filtros.',
                    actionLabel: 'Novo funcionário',
                    onAction: () => _openCadastro(),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final employee = filtered[index];
                      return Card(
                        child: ListTile(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => DetalhesFuncionarioScreen(
                                employee: employee,
                                onEdit: () => _openCadastro(employee),
                              ),
                            ),
                          ),
                          leading: CircleAvatar(
                            backgroundColor: const Color(0xFFE0F2EC),
                            child: Text(employee.name.substring(0, 1)),
                          ),
                          title: Text(employee.name),
                          subtitle: Text(
                            '${employee.mainSpecialty} · ${employee.phone}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              StatusChip(active: employee.active),
                              IconButton(
                                tooltip: 'Editar funcionário',
                                onPressed: () => _openCadastro(employee),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
