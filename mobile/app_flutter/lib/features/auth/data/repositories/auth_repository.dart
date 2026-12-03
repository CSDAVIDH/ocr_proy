import 'package:dio/dio.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/auth_api_client.dart';
import '../../../../core/security/token_storage.dart';
import '../models/auth_models.dart';

class AuthRepository {
  AuthRepository(this._apiClient, this._tokenStorage);

  final AuthApiClient _apiClient;
  final TokenStorage _tokenStorage;

  Future<AuthResponse> register(RegisterData data) async {
    final response = await _post('/register', data: data.toJson());
    final result = AuthResponse.fromJson(response);
    await _apiClient.storeSessionTokens(result.tokens);
    return result;
  }

  Future<AuthResponse> login(LoginData data) async {
    final response = await _post('/login', data: data.toJson());
    final result = AuthResponse.fromJson(response);
    await _apiClient.storeSessionTokens(result.tokens);
    return result;
  }

  Future<AuthTokens> refreshSession() => _apiClient.refreshSession();

  Future<AuthenticatedUser> getCurrentUser() async {
    try {
      final response = await _apiClient.dio.get<dynamic>(
        '${AuthApiClient.authPrefix}/me',
      );
      return CurrentUserContext.fromJson(_asObject(response.data))
          .toAuthenticatedUser();
    } on DioException catch (error) {
      throw error.error is ApiException
          ? error.error as ApiException
          : ApiException.fromDio(error);
    } on FormatException catch (error) {
      throw ApiException(
        type: ApiFailureType.unexpected,
        message: error.message,
      );
    }
  }

  Future<void> logout() async {
    try {
      final refreshToken = await _tokenStorage.readRefreshToken();
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await _apiClient.dio.post<void>(
          '${AuthApiClient.authPrefix}/logout',
          data: {'refreshToken': refreshToken},
        );
      }
    } on DioException catch (error) {
      throw error.error is ApiException
          ? error.error as ApiException
          : ApiException.fromDio(error);
    } finally {
      try {
        await _tokenStorage.clear();
      } finally {
        _apiClient.markSessionSignedOut();
      }
    }
  }

  Future<Map<String, dynamic>> _post(
    String path, {
    required Map<String, dynamic> data,
  }) async {
    try {
      final response = await _apiClient.dio.post<dynamic>(
        '${AuthApiClient.authPrefix}$path',
        data: data,
      );
      return _asObject(response.data);
    } on DioException catch (error) {
      throw error.error is ApiException
          ? error.error as ApiException
          : ApiException.fromDio(error);
    } on FormatException catch (error) {
      throw ApiException(
        type: ApiFailureType.unexpected,
        message: error.message,
      );
    }
  }

  Map<String, dynamic> _asObject(Object? value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    throw const FormatException('Resposta inesperada do servidor.');
  }
}
