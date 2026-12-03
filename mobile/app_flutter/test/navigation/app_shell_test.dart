import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_proy/app/navigation/app_shell.dart';
import 'package:ocr_proy/features/auth/data/repositories/auth_repository.dart';
import 'package:ocr_proy/features/auth/presentation/controllers/session_controller.dart';

import '../auth/support.dart';

void main() {
  SessionController createSessionController() {
    final storage = MemoryTokenStorage();
    final apiClient = createAuthApiClient(
      tokenStorage: storage,
      adapter: FunctionAdapter((options) async {
        return jsonResponse(currentUserJson());
      }),
    );
    return SessionController(
      repository: AuthRepository(apiClient, storage),
      tokenStorage: storage,
      apiClient: apiClient,
    );
  }

  testWidgets('shows mobile bottom navigation and Home content', (
    tester,
  ) async {
    final controller = createSessionController();
    addTearDown(controller.dispose);

    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(home: AppShell(sessionController: controller)),
    );

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Ateliê Aurora'), findsOneWidget);
  });

  testWidgets('shows desktop NavigationRail', (tester) async {
    final controller = createSessionController();
    addTearDown(controller.dispose);

    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(home: AppShell(sessionController: controller)),
    );

    expect(find.byType(NavigationRail), findsOneWidget);
  });

  testWidgets('switches from Home to Clientes', (tester) async {
    final controller = createSessionController();
    addTearDown(controller.dispose);

    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(home: AppShell(sessionController: controller)),
    );

    await tester.tap(find.text('Clientes').first);
    await tester.pumpAndSettle();

    expect(find.text('Clientes'), findsWidgets);
  });
}
