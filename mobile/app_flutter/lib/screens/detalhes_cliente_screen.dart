import 'package:flutter/material.dart';

import '../models/cadastros_models.dart';
import '../shared/widgets/cadastro_widgets.dart';

class DetalhesClienteScreen extends StatelessWidget {
  const DetalhesClienteScreen({
    super.key,
    required this.client,
    required this.onEdit,
  });

  final ClientRecord client;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Detalhes do cliente'),
      actions: [
        IconButton(
          tooltip: 'Editar cliente',
          onPressed: onEdit,
          icon: const Icon(Icons.edit_outlined),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FormCard(
          child: Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: const Color(0xFFE0F2EC),
                child: Text(
                  client.name.substring(0, 1),
                  style: const TextStyle(fontSize: 24),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      client.name,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    Text(client.type),
                  ],
                ),
              ),
              StatusChip(active: client.active),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionHeader(title: 'Contato'),
        FormCard(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.phone_outlined),
                title: const Text('Telefone'),
                subtitle: Text(client.phone),
              ),
              if (client.document != null)
                ListTile(
                  leading: const Icon(Icons.badge_outlined),
                  title: Text(client.type == 'Pessoa física' ? 'CPF' : 'CNPJ'),
                  subtitle: Text(client.document!),
                ),
              const ListTile(
                leading: Icon(Icons.location_on_outlined),
                title: Text('Endereço'),
                subtitle: Text(
                  'Dados disponíveis após integração com o cadastro.',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: PrimaryActionButton(
            label: 'Editar cliente',
            icon: Icons.edit_outlined,
            onPressed: onEdit,
          ),
        ),
      ],
    ),
  );
}
