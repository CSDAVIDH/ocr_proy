import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ocr_proy/features/auth/data/models/auth_models.dart';
import 'package:ocr_proy/features/auth/data/repositories/auth_repository.dart';
import 'package:ocr_proy/features/auth/presentation/controllers/session_controller.dart';

import 'support.dart';

void main() {
  group('SessionController', () {
    test(
      'starts unauthenticated without making an API request when tokens are absent',
      () async {
        var requests = 0;
        final storage = MemoryTokenStorage();
        final adapter = FunctionAdapter((options) async {
          requests++;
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

        await controller.initialize();

        expect(controller.status, SessionStatus.unauthenticated);
        expect(requests, 0);
      },
    );

    test('restores a valid session by checking /me', () async {
      final storage = MemoryTokenStorage(
        accessToken: 'access',
        refreshToken: 'refresh',
      );
      final adapter = FunctionAdapter((options) async {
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

      await controller.initialize();

      expect(controller.status, SessionStatus.authenticated);
      expect(controller.user?.id, 'user-1');
      expect(controller.hasStoredCredentials, isTrue);
    });

    test(
      'preserves credentials and allows retry after a temporary network failure',
      () async {
        var offline = true;
        final storage = MemoryTokenStorage(
          accessToken: 'access',
          refreshToken: 'refresh',
        );
        final adapter = FunctionAdapter((options) async {
          if (offline) {
            throw DioException.connectionError(
              requestOptions: options,
              reason: 'offline',
            );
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

        await controller.initialize();

        expect(controller.status, SessionStatus.error);
        expect(controller.hasStoredCredentials, isTrue);
        expect(storage.refreshToken, 'refresh');
        expect(controller.errorMessage, contains('conectar'));

        offline = false;
        await controller.retrySessionRestore();

        expect(controller.status, SessionStatus.authenticated);
        expect(controller.user?.workshopId, 'workshop-1');
      },
    );

    test(
      'allows retry when secure storage cannot be read during restoration',
      () async {
        final storage = MemoryTokenStorage()..failRead = true;
        final adapter = FunctionAdapter((options) async {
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

        await controller.initialize();

        expect(controller.status, SessionStatus.error);
        expect(controller.canRetrySessionRestore, isTrue);

        storage.failRead = false;
        await controller.retrySessionRestore();

        expect(controller.status, SessionStatus.unauthenticated);
        expect(controller.canRetrySessionRestore, isFalse);
      },
    );

    test(
      'logs in and reports failed credentials without losing the form state',
      () async {
        final storage = MemoryTokenStorage();
        final adapter = FunctionAdapter((options) async {
          if (options.uri.path.endsWith('/login')) {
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

        await controller.initialize();
        await controller.login(
          const LoginData(email: 'ana@example.com', password: 'wrong'),
        );

        expect(controller.status, SessionStatus.error);
        expect(controller.errorMessage, 'E-mail ou senha incorretos.');
        expect(storage.accessToken, isNull);
      },
    );

    test(
      'clears tokens and returns to login after the refresh token is rejected',
      () async {
        final storage = MemoryTokenStorage(
          accessToken: 'access',
          refreshToken: 'refresh',
        );
        final adapter = FunctionAdapter((options) async {
          return jsonResponse({'message': 'Expired'}, statusCode: 401);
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

        await controller.initialize();

        expect(controller.status, SessionStatus.unauthenticated);
        expect(controller.hasStoredCredentials, isFalse);
        expect(storage.accessToken, isNull);
        expect(storage.refreshToken, isNull);
      },
    );

    test('logout clears credentials and ends the local session', () async {
      final storage = MemoryTokenStorage(
        accessToken: 'access',
        refreshToken: 'refresh',
      );
      final adapter = FunctionAdapter((options) async {
        return jsonResponse(null, statusCode: 204);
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

      await controller.logout();

      expect(controller.status, SessionStatus.unauthenticated);
      expect(storage.accessToken, isNull);
      expect(storage.refreshToken, isNull);
    });
  });
}
