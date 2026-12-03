import 'package:flutter/foundation.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/auth_api_client.dart';
import '../../../../core/security/token_storage.dart';
import '../../data/models/auth_models.dart';
import '../../data/repositories/auth_repository.dart';

class SessionController extends ChangeNotifier {
  factory SessionController({
    required AuthRepository repository,
    required TokenStorage tokenStorage,
    required AuthApiClient apiClient,
  }) => SessionController._(
    repository: repository,
    tokenStorage: tokenStorage,
    apiClient: apiClient,
  );

  SessionController._({
    required this._repository,
    required this._tokenStorage,
    required this._apiClient,
  }) {
    _apiClient.onSessionExpired = _onSessionExpired;
  }

  final AuthRepository _repository;
  final TokenStorage _tokenStorage;
  final AuthApiClient _apiClient;

  SessionStatus _status = SessionStatus.initializing;
  AuthenticatedUser? _user;
  String? _errorMessage;
  bool _hasStoredCredentials = false;
  bool _canRetrySessionRestore = false;
  bool _busy = false;

  SessionStatus get status => _status;
  AuthenticatedUser? get user => _user;
  String? get errorMessage => _errorMessage;
  bool get hasStoredCredentials => _hasStoredCredentials;
  bool get canRetrySessionRestore => _canRetrySessionRestore;

  Future<void> initialize() async {
    if (_busy) return;
    _busy = true;
    _status = SessionStatus.initializing;
    _errorMessage = null;
    _canRetrySessionRestore = false;
    notifyListeners();
    try {
      final accessToken = await _tokenStorage.readAccessToken();
      final refreshToken = await _tokenStorage.readRefreshToken();
      _hasStoredCredentials =
          (accessToken != null && accessToken.isNotEmpty) ||
          (refreshToken != null && refreshToken.isNotEmpty);
      if (!_hasStoredCredentials) {
        _user = null;
        _status = SessionStatus.unauthenticated;
      } else {
        _canRetrySessionRestore = true;
        _user = await _repository.getCurrentUser();
        _canRetrySessionRestore = false;
        _status = SessionStatus.authenticated;
      }
    } on ApiException catch (error) {
      if (error.type == ApiFailureType.unauthorized) {
        try {
          await _tokenStorage.clear();
          _apiClient.markSessionSignedOut();
          _hasStoredCredentials = false;
          _canRetrySessionRestore = false;
          _user = null;
          _status = SessionStatus.unauthenticated;
        } on Exception {
          _canRetrySessionRestore = false;
          _errorMessage =
              'A sessão expirou, mas não foi possível limpar as credenciais seguras.';
          _status = SessionStatus.error;
        }
      } else {
        _canRetrySessionRestore = true;
        _errorMessage = error.userMessage;
        _status = SessionStatus.error;
      }
    } on Exception {
      _canRetrySessionRestore = true;
      _errorMessage =
          'Não foi possível validar sua sessão. Verifique a conexão e tente novamente.';
      _status = SessionStatus.error;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> login(LoginData data) =>
      _authenticate(() => _repository.login(data));

  Future<void> register(RegisterData data) =>
      _authenticate(() => _repository.register(data));

  Future<void> _authenticate(
    Future<AuthResponse> Function() authenticate,
  ) async {
    if (_busy) return;
    _busy = true;
    _status = SessionStatus.loading;
    _errorMessage = null;
    _canRetrySessionRestore = false;
    notifyListeners();
    try {
      final response = await authenticate();
      _user = response.user;
      _hasStoredCredentials = true;
      _canRetrySessionRestore = false;
      _status = SessionStatus.authenticated;
    } on ApiException catch (error) {
      _user = null;
      _canRetrySessionRestore = false;
      _errorMessage = error.userMessage;
      _status = SessionStatus.error;
    } on Exception {
      _user = null;
      _canRetrySessionRestore = false;
      _errorMessage = 'Não foi possível concluir. Tente novamente.';
      _status = SessionStatus.error;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> retrySessionRestore() => initialize();

  Future<void> logout() async {
    if (_busy) return;
    _busy = true;
    _status = SessionStatus.loading;
    _errorMessage = null;
    notifyListeners();
    String? logoutMessage;
    try {
      await _repository.logout();
    } on Exception {
      logoutMessage =
          'A sessão foi encerrada na interface, mas não foi possível confirmar a revogação no servidor ou limpar as credenciais locais.';
    } finally {
      _user = null;
      _hasStoredCredentials = false;
      _canRetrySessionRestore = false;
      _status = SessionStatus.unauthenticated;
      _errorMessage = logoutMessage;
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> _onSessionExpired() async {
    _apiClient.markSessionSignedOut();
    _user = null;
    _hasStoredCredentials = false;
    _canRetrySessionRestore = false;
    _status = SessionStatus.unauthenticated;
    _errorMessage = 'Sua sessão expirou. Entre novamente.';
    notifyListeners();
  }
}
