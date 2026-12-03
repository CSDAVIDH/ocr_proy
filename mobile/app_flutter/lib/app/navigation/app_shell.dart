import 'package:flutter/material.dart';

import '../../features/auth/presentation/controllers/session_controller.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../screens/clientes_screen.dart';
import '../../screens/funcionarios_screen.dart';
import '../../screens/meu_perfil_screen.dart';
import '../../screens/ocr_demo_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.sessionController});

  final SessionController sessionController;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final destinations = const [
      NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Início'),
      NavigationDestination(
        icon: Icon(Icons.description_outlined),
        label: 'Ordens',
      ),
      NavigationDestination(
        icon: Icon(Icons.people_outline),
        label: 'Clientes',
      ),
      NavigationDestination(
        icon: Icon(Icons.badge_outlined),
        label: 'Funcionários',
      ),
      NavigationDestination(
        icon: Icon(Icons.person_outline),
        label: 'Meu perfil',
      ),
    ];
    final screens = [
      const HomeScreen(),
      OcrDemoScreen(sessionController: widget.sessionController),
      const ClientesScreen(),
      const FuncionariosScreen(),
      const MeuPerfilScreen(),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 900) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _index,
                  labelType: NavigationRailLabelType.all,
                  backgroundColor: Colors.white,
                  indicatorColor: const Color(0xFFE0F2EC),
                  onDestinationSelected: (index) =>
                      setState(() => _index = index),
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: Icon(Icons.home),
                      label: Text('Início'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.description_outlined),
                      selectedIcon: Icon(Icons.description),
                      label: Text('Ordens'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.people_outline),
                      selectedIcon: Icon(Icons.people),
                      label: Text('Clientes'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.badge_outlined),
                      selectedIcon: Icon(Icons.badge),
                      label: Text('Funcionários'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.person_outline),
                      selectedIcon: Icon(Icons.person),
                      label: Text('Meu perfil'),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: IndexedStack(index: _index, children: screens),
                ),
              ],
            ),
          );
        }
        return Scaffold(
          body: IndexedStack(index: _index, children: screens),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (index) => setState(() => _index = index),
            destinations: destinations,
          ),
        );
      },
    );
  }
}
