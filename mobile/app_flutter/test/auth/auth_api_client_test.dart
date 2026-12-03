import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ocr_proy/core/network/api_exception.dart';

import 'support.dart';

void main() {
  group('AuthApiClient interceptor', () {
    test('adds Bearer authorization to protected requests', () async {
      final storage = MemoryTokenStorage(accessToken: 'access');
      String? authorization;
      final adapter = FunctionAdapter((options) async {
        authorization = options.headers['Authorization'] as String?;
        return jsonResponse({'ok': true});
      });
      final client = createAuthApiClient(
        tokenStorage: storage,
        adapter: adapter,
      );

      await client.dio.get<dynamic>('/protected');

      expect(authorization, 'Bearer access');
    });

    test('shares one rotation across concurrent 401 responses', () async {
      var refreshRequests = 0;
      final retriedAuthorizations = <String?>[];
      final storage = MemoryTokenStorage(
        accessToken: 'access-old',
        refreshToken: 'refresh-old',
      );
      final adapter = FunctionAdapter((options) async {
        final path = options.uri.path;
        if (path.endsWith('/refresh')) {
          refreshRequests++;
          await Future<void>.delayed(const Duration(milliseconds: 10));
          return jsonResponse({
            'accessToken': 'access-new',
            'refreshToken': 'refresh-new',
            'tokenType': 'Bearer',
            'expiresIn': 900,
          });
        }
        final authorization = options.headers['Authorization'] as String?;
        if (authorization == 'Bearer access-new') {
          retriedAuthorizations.add(authorization);
          return jsonResponse({'ok': true});
        }
        if (path.endsWith('/slow')) {
          await Future<void>.delayed(const Duration(milliseconds: 40));
        }
        return jsonResponse({'message': 'Expired'}, statusCode: 401);
      });
      final client = createAuthApiClient(
        tokenStorage: storage,
        adapter: adapter,
      );

      final responses = await Future.wait([
        client.dio.get<dynamic>('/fast'),
        client.dio.get<dynamic>('/slow'),
      ]);

      expect(responses, hasLength(2));
      expect(refreshRequests, 1);
      expect(retriedAuthorizations, ['Bearer access-new', 'Bearer access-new']);
      expect(storage.accessToken, 'access-new');
      expect(storage.refreshToken, 'refresh-new');
    });

    test('clears credentials when refresh is definitively rejected', () async {
      var expirationCallbacks = 0;
      final storage = MemoryTokenStorage(
        accessToken: 'access-old',
        refreshToken: 'refresh-old',
      );
      final adapter = FunctionAdapter((options) async {
        return jsonResponse({
          'message': 'Invalid refresh token',
        }, statusCode: 401);
      });
      final client =
          createAuthApiClient(tokenStorage: storage, adapter: adapter)
            ..onSessionExpired = () async {
              expirationCallbacks++;
            };

      await expectLater(
        client.dio.get<dynamic>('/protected'),
        throwsA(
          isA<DioException>().having(
            (error) => error.error,
            'mapped error',
            isA<ApiException>(),
          ),
        ),
      );

      expect(storage.accessToken, isNull);
      expect(storage.refreshToken, isNull);
      expect(expirationCallbacks, 1);
    });

    test(
      'does not renew after the retried request also receives 401',
      () async {
        var resourceRequests = 0;
        var refreshRequests = 0;
        final storage = MemoryTokenStorage(
          accessToken: 'access-old',
          refreshToken: 'refresh-old',
        );
        final adapter = FunctionAdapter((options) async {
          if (options.uri.path.endsWith('/refresh')) {
            refreshRequests++;
            return jsonResponse({
              'accessToken': 'access-new',
              'refreshToken': 'refresh-new',
              'tokenType': 'Bearer',
              'expiresIn': 900,
            });
          }
          resourceRequests++;
          return jsonResponse({'message': 'Rejected'}, statusCode: 401);
        });
        var expirationCallbacks = 0;
        final client =
            createAuthApiClient(tokenStorage: storage, adapter: adapter)
              ..onSessionExpired = () async {
                expirationCallbacks++;
              };

        await expectLater(
          client.dio.get<dynamic>('/protected'),
          throwsA(isA<DioException>()),
        );

        expect(resourceRequests, 2);
        expect(refreshRequests, 1);
        expect(expirationCallbacks, 1);
        expect(storage.accessToken, isNull);
      },
    );

    test(
      'excludes login, register, refresh, and logout from automatic renewal',
      () async {
        var refreshRequests = 0;
        final storage = MemoryTokenStorage(
          accessToken: 'access',
          refreshToken: 'refresh',
        );
        final adapter = FunctionAdapter((options) async {
          if (options.uri.path.endsWith('/refresh')) refreshRequests++;
          return jsonResponse({'message': 'Unauthorized'}, statusCode: 401);
        });
        final client = createAuthApiClient(
          tokenStorage: storage,
          adapter: adapter,
        );

        await expectLater(
          client.dio.post<dynamic>('/api/v1/auth/login'),
          throwsA(isA<DioException>()),
        );
        await expectLater(
          client.dio.post<dynamic>('/api/v1/auth/register'),
          throwsA(isA<DioException>()),
        );
        await expectLater(
          client.dio.post<dynamic>('/api/v1/auth/refresh'),
          throwsA(isA<DioException>()),
        );
        await expectLater(
          client.dio.post<dynamic>('/api/v1/auth/logout'),
          throwsA(isA<DioException>()),
        );

        expect(refreshRequests, 1);
      },
    );

    test(
      'preserves credentials if refresh fails due to a server error',
      () async {
        final storage = MemoryTokenStorage(
          accessToken: 'access-old',
          refreshToken: 'refresh-old',
        );
        final adapter = FunctionAdapter((options) async {
          if (options.uri.path.endsWith('/refresh')) {
            return jsonResponse({'message': 'Unavailable'}, statusCode: 503);
          }
          return jsonResponse({'message': 'Expired'}, statusCode: 401);
        });
        final client = createAuthApiClient(
          tokenStorage: storage,
          adapter: adapter,
        );

        await expectLater(
          client.dio.get<dynamic>('/protected'),
          throwsA(isA<DioException>()),
        );

        expect(storage.accessToken, 'access-old');
        expect(storage.refreshToken, 'refresh-old');
      },
    );

    test('preserves credentials when secure storage fails during refresh', () async {
      final storage = MemoryTokenStorage(
        accessToken: 'access-old',
        refreshToken: 'refresh-old',
      );
      final adapter = FunctionAdapter((options) async {
        if (options.uri.path.endsWith('/protected')) {
          storage.failRead = true;
          return jsonResponse({'message': 'Expired'}, statusCode: 401);
        }
        return jsonResponse({'message': 'Unexpected refresh'});
      });
      final client = createAuthApiClient(
        tokenStorage: storage,
        adapter: adapter,
      );

      await expectLater(
        client.dio.get<dynamic>('/protected'),
        throwsA(isA<DioException>()),
      );

      expect(storage.accessToken, 'access-old');
      expect(storage.refreshToken, 'refresh-old');
    });
  });
}
