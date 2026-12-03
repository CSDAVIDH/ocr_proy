import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../features/auth/presentation/controllers/session_controller.dart';
import '../features/auth/presentation/screens/auth_gate.dart';

class OcrDemoApp extends StatelessWidget {
  const OcrDemoApp({super.key, required this.sessionController});

  final SessionController sessionController;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Confección OCR',
    theme: AppTheme.theme,
    home: AuthGate(sessionController: sessionController),
  );
}

class ConfigurationErrorApp extends StatelessWidget {
  const ConfigurationErrorApp({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Confección OCR',
    theme: AppTheme.errorTheme,
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    ),
  );
}
