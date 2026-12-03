import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ocr_proy/features/auth/data/repositories/auth_repository.dart';
import 'package:ocr_proy/features/auth/presentation/controllers/session_controller.dart';
import 'package:ocr_proy/app/app.dart';

import 'support.dart';

void main() {
  group('AuthGate', () {
    testWidgets('shows a loading state while restoring a stored session', (
      tester,
    ) async {
      final responseGate = Completer<void>();
      final storage = MemoryTokenStorage(
        accessToken: 'access',
        refreshToken: 'refresh',
      );
      final adapter = FunctionAdapter((options) async {
        await responseGate.future;
        return jsonResponse(currentUserJson());
      });
      final apiClient = createAuthApiClient(
        tokenStorage: storage,
        adapter: adapter,
      );
      final controller = SessionController(
        repository: AuthRepository(apiClient, storage),
        tokenStorage: storage,
        apiClient: apiClient,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(OcrDemoApp(sessionController: controller));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      responseGate.complete();
      await tester.pumpAndSettle();

      expect(find.text('Início'), findsWidgets);
      expect(find.text('Ateliê Aurora'), findsOneWidget);
    });

    testWidgets('keeps entered login values when credentials are rejected', (
      tester,
    ) async {
      final loginGate = Completer<void>();
      var loginRequests = 0;
      final storage = MemoryTokenStorage();
      final adapter = FunctionAdapter((options) async {
        if (options.uri.path.endsWith('/login')) {
          loginRequests++;
          await loginGate.future;
          return jsonResponse({
            'message': 'Invalid credentials',
          }, statusCode: 401);
        }
        return jsonResponse(currentUserJson());
      });
      final apiClient = createAuthApiClient(
        tokenStorage: storage,
        adapter: adapter,
      );
      final controller = SessionController(
        repository: AuthRepository(apiClient, storage),
        tokenStorage: storage,
        apiClient: apiClient,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(OcrDemoApp(sessionController: controller));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'ana@example.com',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'wrong');
      await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));

      expect(find.text('Bem-vindo(a)'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      expect(loginRequests, 1);

      loginGate.complete();
      await tester.pumpAndSettle();

      expect(find.text('ana@example.com'), findsOneWidget);
      expect(find.text('E-mail ou senha incorretos.'), findsOneWidget);
      expect(loginRequests, 1);
    });

    testWidgets('shows registration requirements before submitting', (
      tester,
    ) async {
      final storage = MemoryTokenStorage();
      final adapter = FunctionAdapter((options) async {
        return jsonResponse(authResponseJson());
      });
      final apiClient = createAuthApiClient(
        tokenStorage: storage,
        adapter: adapter,
      );
      final controller = SessionController(
        repository: AuthRepository(apiClient, storage),
        tokenStorage: storage,
        apiClient: apiClient,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(OcrDemoApp(sessionController: controller));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Criar conta').first);
      await tester.pumpAndSettle();

      expect(find.text('Seu nome'), findsOneWidget);
      expect(find.text('Nome do ateliê'), findsOneWidget);
      expect(find.text('Confirmar senha'), findsOneWidget);
      expect(find.text('Use de 12 a 128 caracteres.'), findsOneWidget);

      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Criar conta'),
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Criar conta'));
      await tester.pumpAndSettle();

      expect(find.text('Informe seu nome.'), findsOneWidget);
      expect(find.text('Informe um e-mail válido.'), findsOneWidget);
      expect(
        find.text('A senha deve ter entre 12 e 128 caracteres.'),
        findsOneWidget,
      );
    });
  });
}
