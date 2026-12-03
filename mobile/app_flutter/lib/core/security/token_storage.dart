import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class TokenStorage {
  Future<String?> readAccessToken();
  Future<String?> readRefreshToken();
  Future<void> saveTokens(String accessToken, String refreshToken);
  Future<void> clear();
}

abstract interface class SecureStorageDriver {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class FlutterSecureStorageDriver implements SecureStorageDriver {
  FlutterSecureStorageDriver([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage(this._storage);

  static const _accessTokenKey = 'auth.access_token';
  static const _refreshTokenKey = 'auth.refresh_token';

  final SecureStorageDriver _storage;

  @override
  Future<String?> readAccessToken() => _storage.read(_accessTokenKey);

  @override
  Future<String?> readRefreshToken() => _storage.read(_refreshTokenKey);

  @override
  Future<void> saveTokens(String accessToken, String refreshToken) async {
    await _storage.write(_accessTokenKey, accessToken);
    try {
      await _storage.write(_refreshTokenKey, refreshToken);
    } on Exception {
      await clear();
      rethrow;
    }
  }

  @override
  Future<void> clear() async {
    Object? firstError;
    StackTrace? firstStackTrace;
    try {
      await _storage.delete(_accessTokenKey);
    } on Object catch (error, stackTrace) {
      firstError = error;
      firstStackTrace = stackTrace;
    }
    try {
      await _storage.delete(_refreshTokenKey);
    } on Object catch (error, stackTrace) {
      firstError ??= error;
      firstStackTrace ??= stackTrace;
    }
    if (firstError != null && firstStackTrace != null) {
      Error.throwWithStackTrace(firstError, firstStackTrace);
    }
  }
}
