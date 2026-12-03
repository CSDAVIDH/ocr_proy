import 'package:flutter_test/flutter_test.dart';

import 'package:ocr_proy/features/auth/data/models/auth_models.dart';

import 'support.dart';

void main() {
  group('authentication models', () {
    test('deserializes and serializes token fields', () {
      final tokens = AuthTokens.fromJson(authResponseJson());

      expect(tokens.accessToken, 'access-1');
      expect(tokens.refreshToken, 'refresh-1');
      expect(tokens.tokenType, 'Bearer');
      expect(tokens.expiresIn, 900);
      expect(tokens.toJson()['expiresIn'], 900);
    });

    test('rejects missing required token fields', () {
      expect(
        () => AuthTokens.fromJson({'accessToken': 'access-1'}),
        throwsFormatException,
      );
    });

    test('parses the login response and current-user contract', () {
      final response = AuthResponse.fromJson(authResponseJson());
      final context = CurrentUserContext.fromJson(currentUserJson());

      expect(response.user.id, 'user-1');
      expect(response.user.workshopId, 'workshop-1');
      expect(response.user.role, 'OWNER');
      expect(
        context.toAuthenticatedUser().workshopId,
        response.user.workshopId,
      );
    });

    test('parses an optional workshop returned with the user', () {
      final user = AuthenticatedUser.fromJson({
        'id': 'user-1',
        'workshop': {'id': 'workshop-1', 'name': 'Ateliê', 'role': 'OWNER'},
      });

      expect(user.workshop?.id, 'workshop-1');
      expect(user.workshop?.name, 'Ateliê');
      expect(user.role, 'OWNER');
    });

    test('rejects incomplete user and /me responses', () {
      expect(
        () => AuthenticatedUser.fromJson({'id': 'user-1'}),
        throwsFormatException,
      );
      expect(
        () => CurrentUserContext.fromJson({'userId': 'user-1'}),
        throwsFormatException,
      );
    });

    test('serializes only the backend registration and login fields', () {
      const registration = RegisterData(
        name: ' Ana ',
        email: ' ANA@EXAMPLE.COM ',
        password: 'a-secure-password',
        workshopName: ' Oficina ',
      );
      const login = LoginData(
        email: ' ANA@EXAMPLE.COM ',
        password: 'a-secure-password',
      );

      expect(registration.toJson(), {
        'name': 'Ana',
        'email': 'ana@example.com',
        'password': 'a-secure-password',
        'workshopName': 'Oficina',
      });
      expect(login.toJson(), {
        'email': 'ana@example.com',
        'password': 'a-secure-password',
      });
    });
  });
}
