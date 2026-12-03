import 'package:flutter_test/flutter_test.dart';

import 'package:ocr_proy/core/security/token_storage.dart';

void main() {
  group('SecureTokenStorage', () {
    test('stores, reads, and removes both tokens using secure storage keys', () async {
      final driver = _MemorySecureStorageDriver();
      final storage = SecureTokenStorage(driver);

      await storage.saveTokens('access', 'refresh');
      expect(await storage.readAccessToken(), 'access');
      expect(await storage.readRefreshToken(), 'refresh');

      await storage.clear();
      expect(await storage.readAccessToken(), isNull);
      expect(await storage.readRefreshToken(), isNull);
    });

    test('still attempts to delete refresh token if access-token deletion fails', () async {
      final driver = _MemorySecureStorageDriver()
        ..values['auth.access_token'] = 'access'
        ..values['auth.refresh_token'] = 'refresh'
        ..failDeleteKey = 'auth.access_token';
      final storage = SecureTokenStorage(driver);

      await expectLater(storage.clear(), throwsStateError);
      expect(driver.deleteAttempts, contains('auth.refresh_token'));
      expect(driver.values['auth.refresh_token'], isNull);
    });

    test('propagates read and write failures', () async {
      final driver = _MemorySecureStorageDriver();
      final storage = SecureTokenStorage(driver);

      driver.failReadKey = 'auth.access_token';
      await expectLater(storage.readAccessToken(), throwsException);

      driver
        ..failReadKey = null
        ..failWriteKey = 'auth.refresh_token';
      await expectLater(storage.saveTokens('access', 'refresh'), throwsException);
      expect(driver.values, isEmpty);
    });
  });
}

class _MemorySecureStorageDriver implements SecureStorageDriver {
  final values = <String, String>{};
  final deleteAttempts = <String>[];
  String? failReadKey;
  String? failWriteKey;
  String? failDeleteKey;

  @override
  Future<String?> read(String key) async {
    if (key == failReadKey) throw Exception('read failed');
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    if (key == failWriteKey) throw Exception('write failed');
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    deleteAttempts.add(key);
    if (key == failDeleteKey) throw StateError('delete failed');
    values.remove(key);
  }
}
