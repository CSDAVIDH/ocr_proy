import 'package:flutter/material.dart';

import '../models/cadastros_models.dart';
import '../shared/widgets/cadastro_widgets.dart';
import 'cadastro_cliente_screen.dart';
import 'detalhes_cliente_screen.dart';

class ClientesScreen extends StatefulWidget {
  const ClientesScreen({super.key});

  @override
  State<ClientesScreen> createState() => _ClientesScreenState();
}

class _ClientesScreenState extends State<ClientesScreen> {
  final _search = TextEditingController();
  final _clients = <ClientRecord>[
    const ClientRecord(
      id: '1',
      name: 'Centro Educacional Hyarte',
      phone: '(34) 3219-7748',
      type: 'Pessoa jurídica',
      document: '22.222.222/0001-22',
      active: true,
    ),
    const ClientRecord(
      id: '2',
      name: 'Ana Oliveira',
      phone: '(34) 99999-1122',
      type: 'Pessoa física',
      document: '123.456.789-00',
      active: true,
    ),
  ];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openCadastro([ClientRecord? client]) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CadastroClienteScreen(client: client)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerRight();
    final filtered = _clients.where((client) {
      return client.name.toLowerRight().contains(query) ||
          client.phone.contains(query);
    }).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Clientes'),
        actions: [
          IconButton(
            tooltip: 'Novo cliente',
            onPressed: () => _openCadastro(),
            icon: const Icon(Icons.person_add_alt_1),
          ),
        ],
      ),
      floatingActionButton: FilledButton.icon(
        onPressed: () => _openCadastro(),
        icon: const Icon(Icons.add),
        label: const Text('Novo cliente'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              key: const ValueKey('clientSearch'),
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Buscar cliente',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? EmptyCadastros(
                    title: 'Nenhum cliente encontrado',
                    message: 'Cadastre um cliente ou ajuste o termo da busca.',
                    actionLabel: 'Novo cliente',
                    onAction: () => _openCadastro(),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      final columns = width >= 900
                          ? 3
                          : width >= 600
                          ? 2
                          : 1;
                      return GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          mainAxisExtent: 188,
                        ),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final client = filtered[index];
                          return Card(
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => DetalhesClienteScreen(
                                    client: client,
                                    onEdit: () => _openCadastro(client),
                                  ),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          backgroundColor: const Color(
                                            0xFFE0F2EC,
                                          ),
                                          child: Text(
                                            client.name.substring(0, 1),
                                          ),
                                        ),
                                        const Spacer(),
                                        StatusChip(active: client.active),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      client.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(client.type),
                                    Text(client.phone),
                                    if (client.document != null)
                                      Text(
                                        client.document!,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
                                      ),
                                    const Spacer(),
                                    Row(
                                      children: [
                                        TextButton.icon(
                                          onPressed: () =>
                                              Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      DetalhesClienteScreen(
                                                        client: client,
                                                        onEdit: () =>
                                                            _openCadastro(
                                                              client,
                                                            ),
                                                      ),
                                                ),
                                              ),
                                          icon: const Icon(
                                            Icons.visibility_outlined,
                                          ),
                                          label: const Text('Consultar'),
                                        ),
                                        IconButton(
                                          tooltip: 'Editar',
                                          onPressed: () =>
                                              _openCadastro(client),
                                          icon: const Icon(Icons.edit_outlined),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

extension on String {
  String toLowerRight() => toLowerCase();
}
