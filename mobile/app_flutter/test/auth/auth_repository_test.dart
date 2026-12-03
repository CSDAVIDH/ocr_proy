import 'package:flutter_test/flutter_test.dart';

import 'package:ocr_proy/features/auth/data/models/auth_models.dart';
import 'package:ocr_proy/core/network/api_exception.dart';
import 'package:ocr_proy/features/auth/data/repositories/auth_repository.dart';

import 'support.dart';

void main() {
  group('AuthRepository', () {
    test('registers with backend fields and persists returned tokens', () async {
      late Map<String, dynamic> body;
      final storage = MemoryTokenStorage();
      final adapter = FunctionAdapter((options) async {
        body = decodeRequestBody(options);
        return jsonResponse(authResponseJson());
      });
      final repository = AuthRepository(
        createAuthApiClient(tokenStorage: storage, adapter: adapter),
        storage,
      );

      final response = await repository.register(
        const RegisterData(
          name: 'Ana',
          email: 'ana@example.com',
          password: 'a-secure-password',
          workshopName: 'Oficina',
        ),
      );

      expect(body.keys, containsAll(['name', 'email', 'password', 'workshopName']));
      expect(body, isNot(contains('workshopId')));
      expect(response.user.id, 'user-1');
      expect(storage.accessToken, 'access-1');
      expect(storage.refreshToken, 'refresh-1');
    });

    test('logs in and normalizes the email sent to the backend', () async {
      late Map<String, dynamic> body;
      final storage = MemoryTokenStorage();
      final adapter = FunctionAdapter((options) async {
        body = decodeRequestBody(options);
        return jsonResponse(authResponseJson());
      });
      final repository = AuthRepository(
        createAuthApiClient(tokenStorage: storage, adapter: adapter),
        storage,
      );

      final response = await repository.login(
        const LoginData(email: ' ANA@EXAMPLE.COM ', password: 'secret'),
      );

      expect(body, {'email': 'ana@example.com', 'password': 'secret'});
      expect(response.tokens.accessToken, 'access-1');
      expect(storage.refreshToken, 'refresh-1');
    });

    test('maps failed login and does not attempt refresh', () async {
      var refreshRequests = 0;
      final storage = MemoryTokenStorage(
        accessToken: 'access',
        refreshToken: 'refresh',
      );
      final adapter = FunctionAdapter((options) async {
        if (options.uri.path.endsWith('/refresh')) refreshRequests++;
        return jsonResponse(
          {'message': 'Invalid credentials'},
          statusCode: 401,
        );
      });
      final repository = AuthRepository(
        createAuthApiClient(tokenStorage: storage, adapter: adapter),
        storage,
      );

      await expectLater(
        repository.login(
          const LoginData(email: 'ana@example.com', password: 'wrong'),
        ),
        throwsA(
          isA<ApiException>().having(
            (error) => error.type,
            'type',
            ApiFailureType.unauthorized,
          ),
        ),
      );
      expect(refreshRequests, 0);
    });

    test('reads the exact /me response and sends the Bearer token', () async {
      final storage = MemoryTokenStorage(accessToken: 'access');
      String? authorization;
      final adapter = FunctionAdapter((options) async {
        authorization = options.headers['Authorization'] as String?;
        return jsonResponse(currentUserJson());
      });
      final repository = AuthRepository(
        createAuthApiClient(tokenStorage: storage, adapter: adapter),
        storage,
      );

      final user = await repository.getCurrentUser();

      expect(authorization, 'Bearer access');
      expect(user.id, 'user-1');
      expect(user.workshopId, 'workshop-1');
      expect(user.role, 'OWNER');
    });

    test('sends the refresh token on logout and clears local credentials', () async {
      final storage = MemoryTokenStorage(
        accessToken: 'access',
        refreshToken: 'refresh',
      );
      late Map<String, dynamic> body;
      String? authorization;
      final adapter = FunctionAdapter((options) async {
        body = decodeRequestBody(options);
        authorization = options.headers['Authorization'] as String?;
        return jsonResponse(null, statusCode: 204);
      });
      final repository = AuthRepository(
        createAuthApiClient(tokenStorage: storage, adapter: adapter),
        storage,
      );

      await repository.logout();

      expect(body, {'refreshToken': 'refresh'});
      expect(authorization, isNull);
      expect(storage.accessToken, isNull);
      expect(storage.refreshToken, isNull);
    });
  });
}
