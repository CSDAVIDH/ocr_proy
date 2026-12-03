import 'package:flutter_test/flutter_test.dart';

import 'package:ocr_proy/core/config/api_config.dart';
import 'package:ocr_proy/core/network/auth_api_client.dart';
import 'package:ocr_proy/features/auth/data/repositories/auth_repository.dart';
import 'package:ocr_proy/features/auth/presentation/controllers/session_controller.dart';
import 'package:ocr_proy/core/security/token_storage.dart';

import 'package:ocr_proy/app/app.dart';

void main() {
  testWidgets('muestra login cuando no hay sesión guardada', (
    WidgetTester tester,
  ) async {
    final tokenStorage = _MemoryTokenStorage();
    final apiClient = AuthApiClient(
      config: ApiConfig.fromEnvironment(value: 'http://localhost:3000'),
      tokenStorage: tokenStorage,
    );
    final sessionController = SessionController(
      repository: AuthRepository(apiClient, tokenStorage),
      tokenStorage: tokenStorage,
      apiClient: apiClient,
    );

    addTearDown(sessionController.dispose);
    await tester.pumpWidget(OcrDemoApp(sessionController: sessionController));
    await tester.pumpAndSettle();

    expect(find.text('Bem-vindo(a)'), findsOneWidget);
    expect(find.text('E-mail'), findsOneWidget);
    expect(find.text('Senha'), findsOneWidget);
    expect(find.text('Entrar'), findsOneWidget);
    expect(find.text('Criar conta'), findsOneWidget);
  });
}

class _MemoryTokenStorage implements TokenStorage {
  String? accessToken;
  String? refreshToken;

  @override
  Future<String?> readAccessToken() async => accessToken;

  @override
  Future<String?> readRefreshToken() async => refreshToken;

  @override
  Future<void> saveTokens(String accessToken, String refreshToken) async {
    this.accessToken = accessToken;
    this.refreshToken = refreshToken;
  }

  @override
  Future<void> clear() async {
    accessToken = null;
    refreshToken = null;
  }
}
