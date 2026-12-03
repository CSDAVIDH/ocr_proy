import 'package:flutter/material.dart';

import '../models/cadastros_models.dart';
import '../shared/widgets/cadastro_widgets.dart';

class DetalhesFuncionarioScreen extends StatelessWidget {
  const DetalhesFuncionarioScreen({
    super.key,
    required this.employee,
    required this.onEdit,
  });

  final EmployeeRecord employee;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Detalhes do funcionário'),
      actions: [
        IconButton(
          tooltip: 'Editar funcionário',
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
                  employee.name.substring(0, 1),
                  style: const TextStyle(fontSize: 24),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      employee.name,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    Text(employee.linkType),
                  ],
                ),
              ),
              StatusChip(active: employee.active),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionHeader(title: 'Especialidades'),
        FormCard(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final specialty in employee.specialties)
                Chip(
                  avatar: specialty == employee.mainSpecialty
                      ? const Icon(Icons.star_outline, size: 18)
                      : null,
                  label: Text(specialty),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionHeader(title: 'Contato'),
        FormCard(
          child: ListTile(
            leading: const Icon(Icons.phone_outlined),
            title: const Text('Telefone'),
            subtitle: Text(employee.phone),
          ),
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: PrimaryActionButton(
            label: 'Editar funcionário',
            icon: Icons.edit_outlined,
            onPressed: onEdit,
          ),
        ),
      ],
    ),
  );
}
