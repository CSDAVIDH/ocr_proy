import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../app/navigation/app_shell.dart';
import '../../data/models/auth_models.dart';
import '../controllers/session_controller.dart';
import 'authentication_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.sessionController});

  final SessionController sessionController;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.sessionController.initialize());
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.sessionController,
    builder: (context, _) {
      final status = widget.sessionController.status;
      if (status == SessionStatus.initializing) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (status == SessionStatus.authenticated ||
          (status == SessionStatus.loading &&
              widget.sessionController.user != null)) {
        return AppShell(sessionController: widget.sessionController);
      }
      return AuthenticationScreen(sessionController: widget.sessionController);
    },
  );
}
