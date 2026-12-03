import 'dart:async';

import 'package:dio/dio.dart';

import '../../features/auth/data/models/auth_models.dart';
import '../config/api_config.dart';
import '../security/token_storage.dart';
import 'api_exception.dart';

typedef SessionExpiredHandler = Future<void> Function();

class AuthApiClient {
  factory AuthApiClient({
    required ApiConfig config,
    required TokenStorage tokenStorage,
    Dio? dio,
    Dio? refreshDio,
  }) => AuthApiClient._(
    config: config,
    tokenStorage: tokenStorage,
    dio: dio,
    refreshDio: refreshDio,
  );

  AuthApiClient._({
    required ApiConfig config,
    required this._tokenStorage,
    Dio? dio,
    Dio? refreshDio,
  }) : dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: config.baseUrl,
               connectTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 15),
               sendTimeout: const Duration(seconds: 15),
               contentType: Headers.jsonContentType,
               responseType: ResponseType.json,
             ),
           ),
       _refreshDio =
           refreshDio ??
           Dio(
             BaseOptions(
               baseUrl: config.baseUrl,
               connectTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 15),
               sendTimeout: const Duration(seconds: 15),
               contentType: Headers.jsonContentType,
               responseType: ResponseType.json,
             ),
           ) {
    this.dio.interceptors.add(_AuthInterceptor(this, this.dio, _tokenStorage));
  }

  static const authPrefix = '/api/v1/auth';

  final TokenStorage _tokenStorage;
  final Dio _refreshDio;
  final Dio dio;

  Future<AuthTokens?>? _refreshOperation;
  Future<void>? _expirationOperation;
  bool _sessionInvalidated = false;
  SessionExpiredHandler? onSessionExpired;

  Future<AuthTokens> refreshSession() async {
    final tokens = await _singleFlightRefresh();
    if (tokens == null) {
      throw const ApiException(
        type: ApiFailureType.unexpected,
        message: 'A sessão mudou durante a renovação.',
      );
    }
    return tokens;
  }

  Future<void> refreshAfterUnauthorized(String? rejectedAccessToken) async {
    await _singleFlightRefresh(
      rejectedAccessToken: rejectedAccessToken,
      checkRejectedAccessToken: true,
    );
  }

  Future<AuthTokens?> _singleFlightRefresh({
    String? rejectedAccessToken,
    bool checkRejectedAccessToken = false,
  }) {
    final current = _refreshOperation;
    if (current != null) return current;
    if (_sessionInvalidated) {
      return Future<AuthTokens?>.error(_expiredSessionException);
    }
    final shared = _performRefresh(
      rejectedAccessToken: rejectedAccessToken,
      checkRejectedAccessToken: checkRejectedAccessToken,
    ).whenComplete(() {
      _refreshOperation = null;
    });
    _refreshOperation = shared;
    return shared;
  }

  Future<AuthTokens?> _performRefresh({
    String? rejectedAccessToken,
    required bool checkRejectedAccessToken,
  }) async {
    if (checkRejectedAccessToken) {
      try {
        final currentAccessToken = await _tokenStorage.readAccessToken();
        if (currentAccessToken != null &&
            currentAccessToken.isNotEmpty &&
            currentAccessToken != rejectedAccessToken) {
          return null;
        }
      } on Exception {
        throw const ApiException(
          type: ApiFailureType.unexpected,
          message: 'Não foi possível acessar as credenciais seguras.',
        );
      }
    }

    late final String? refreshToken;
    try {
      refreshToken = await _tokenStorage.readRefreshToken();
    } on Exception {
      throw const ApiException(
        type: ApiFailureType.unexpected,
        message: 'Não foi possível acessar as credenciais seguras.',
      );
    }
    if (refreshToken == null || refreshToken.isEmpty) {
      await _expireSession();
      throw _expiredSessionException;
    }

    try {
      final response = await _refreshDio.post<dynamic>(
        '$authPrefix/refresh',
        data: {'refreshToken': refreshToken},
      );
      final tokens = AuthTokens.fromJson(_expectObject(response.data));
      await storeSessionTokens(tokens);
      return tokens;
    } on DioException catch (error) {
      final apiError = ApiException.fromDio(error);
      if (apiError.statusCode == 400 || apiError.statusCode == 401) {
        await _expireSession();
      }
      throw apiError;
    } on FormatException catch (error) {
      await _expireSession();
      throw ApiException(
        type: ApiFailureType.unexpected,
        message: error.message,
      );
    } on Exception {
      await _expireSession();
      throw const ApiException(
        type: ApiFailureType.unexpected,
        message: 'Não foi possível guardar a sessão renovada.',
      );
    }
  }

  Future<void> storeSessionTokens(AuthTokens tokens) async {
    await _tokenStorage.saveTokens(tokens.accessToken, tokens.refreshToken);
    _sessionInvalidated = false;
  }

  void markSessionSignedOut() {
    _sessionInvalidated = true;
  }

  Future<void> invalidateSession() => _expireSession();

  Future<void> _expireSession() {
    final current = _expirationOperation;
    if (current != null) return current;
    if (_sessionInvalidated) return Future<void>.value();
    final operation = () async {
      _sessionInvalidated = true;
      try {
        await _tokenStorage.clear();
      } finally {
        await onSessionExpired?.call();
      }
    }();
    final shared = operation.whenComplete(() {
      _expirationOperation = null;
    });
    _expirationOperation = shared;
    return shared;
  }

  static const _expiredSessionException = ApiException(
    type: ApiFailureType.unauthorized,
    message: 'A sessão expirou. Entre novamente.',
    statusCode: 401,
  );

  static Map<String, dynamic> _expectObject(Object? value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    throw const FormatException('Resposta inesperada do servidor.');
  }
}

class _AuthInterceptor extends Interceptor {
  _AuthInterceptor(this._client, this._dio, this._tokenStorage);

  static const _retriedKey = 'auth.request_retried';

  final AuthApiClient _client;
  final Dio _dio;
  final TokenStorage _tokenStorage;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (_isExcluded(options.path)) {
      handler.next(options);
      return;
    }
    try {
      final token = await _tokenStorage.readAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
      handler.next(options);
    } on Exception {
      handler.reject(
        DioException(
          requestOptions: options,
          error: ApiException(
            type: ApiFailureType.unexpected,
            message: 'Não foi possível acessar as credenciais seguras.',
          ),
        ),
      );
    }
  }

  @override
  Future<void> onError(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    final request = error.requestOptions;
    if (error.response?.statusCode != 401 || _isExcluded(request.path)) {
      handler.next(error);
      return;
    }
    if (request.extra[_retriedKey] == true) {
      try {
        await _client.invalidateSession();
      } on Exception {
        handler.next(
          error.copyWith(
            error: const ApiException(
              type: ApiFailureType.unexpected,
              message: 'Não foi possível limpar as credenciais seguras.',
            ),
          ),
        );
        return;
      }
      handler.next(
        error.copyWith(
          error: const ApiException(
            type: ApiFailureType.unauthorized,
            message: 'A sessão expirou. Entre novamente.',
            statusCode: 401,
          ),
        ),
      );
      return;
    }

    request.extra[_retriedKey] = true;
    try {
      await _client.refreshAfterUnauthorized(
        _bearerToken(request.headers['Authorization']),
      );
      final response = await _dio.fetch<dynamic>(request);
      handler.resolve(response);
    } on DioException catch (retryError) {
      handler.next(retryError);
    } on Exception catch (refreshError) {
      handler.next(
        error.copyWith(
          error: refreshError is ApiException
              ? refreshError
              : const ApiException(
                  type: ApiFailureType.unexpected,
                  message: 'Não foi possível renovar a sessão.',
                ),
        ),
      );
    }
  }

  String? _bearerToken(Object? authorization) {
    if (authorization is! String ||
        !authorization.toLowerCase().startsWith('bearer ')) {
      return null;
    }
    return authorization.substring(7);
  }

  bool _isExcluded(String path) {
    final normalized = path.toLowerCase();
    return normalized.endsWith('/auth/login') ||
        normalized.endsWith('/auth/register') ||
        normalized.endsWith('/auth/refresh') ||
        normalized.endsWith('/auth/logout');
  }
}
