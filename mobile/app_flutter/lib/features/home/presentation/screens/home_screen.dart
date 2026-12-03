import 'package:flutter/material.dart';

import '../../../../shared/widgets/cadastro_widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Início')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Ateliê Aurora',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 4),
        Text(
          'Resumo local de atividades.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final twoColumns = constraints.maxWidth >= 620;
            final cards = [
              const _MetricCard(
                icon: Icons.description_outlined,
                title: 'Ordens de serviço',
                value: '12',
              ),
              const _MetricCard(
                icon: Icons.people_outline,
                title: 'Clientes',
                value: '28',
              ),
              const _MetricCard(
                icon: Icons.badge_outlined,
                title: 'Funcionários',
                value: '8',
              ),
            ];
            if (!twoColumns) {
              return Column(
                children: [
                  for (final card in cards) ...[
                    card,
                    const SizedBox(height: 12),
                  ],
                ],
              );
            }
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final card in cards)
                  SizedBox(width: (constraints.maxWidth - 24) / 3, child: card),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        const SectionHeader(
          title: 'Ações rápidas',
          subtitle: 'Atalhos visuais preparados para os próximos serviços.',
        ),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            PrimaryActionButton(
              label: 'Nova ordem OCR',
              icon: Icons.document_scanner_outlined,
              onPressed: () {},
            ),
            OutlinedButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Novo cliente'),
            ),
            OutlinedButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.person_add),
              label: const Text('Novo funcionário'),
            ),
          ],
        ),
      ],
    ),
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: cadSecondary),
          const SizedBox(height: 12),
          Text(value, style: Theme.of(context).textTheme.headlineSmall),
          Text(title),
        ],
      ),
    ),
  );
}
