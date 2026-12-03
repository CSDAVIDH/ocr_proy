import 'package:flutter/material.dart';

import 'app/app.dart';
import 'core/config/api_config.dart';
import 'core/network/auth_api_client.dart';
import 'core/security/token_storage.dart';
import 'features/auth/data/repositories/auth_repository.dart';
import 'features/auth/presentation/controllers/session_controller.dart';

void main() {
  try {
    final config = ApiConfig.fromEnvironment();
    final tokenStorage = SecureTokenStorage(FlutterSecureStorageDriver());
    final apiClient = AuthApiClient(config: config, tokenStorage: tokenStorage);
    final sessionController = SessionController(
      repository: AuthRepository(apiClient, tokenStorage),
      tokenStorage: tokenStorage,
      apiClient: apiClient,
    );
    runApp(OcrDemoApp(sessionController: sessionController));
  } on ApiConfigurationException catch (error) {
    runApp(ConfigurationErrorApp(message: error.message));
  }
}
