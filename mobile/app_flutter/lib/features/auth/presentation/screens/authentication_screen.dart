import 'package:flutter/material.dart';

import '../../data/models/auth_models.dart';
import '../controllers/session_controller.dart';

class AuthenticationScreen extends StatefulWidget {
  const AuthenticationScreen({super.key, required this.sessionController});

  final SessionController sessionController;

  @override
  State<AuthenticationScreen> createState() => _AuthenticationScreenState();
}

class _AuthenticationScreenState extends State<AuthenticationScreen> {
  bool _showRegistration = false;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.sessionController,
    builder: (context, _) {
      final controller = widget.sessionController;
      final isLoading = controller.status == SessionStatus.loading;
      final errorMessage = controller.errorMessage;
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      Icons.checkroom_outlined,
                      size: 52,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _showRegistration ? 'Criar conta' : 'Bem-vindo(a)',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _showRegistration
                          ? 'Cadastre sua conta e seu ateliê.'
                          : 'Entre para continuar no seu ateliê.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    if (errorMessage != null)
                      _ErrorBanner(
                        message: errorMessage,
                        showRetry:
                            controller.canRetrySessionRestore &&
                            controller.status == SessionStatus.error,
                        onRetry: controller.retrySessionRestore,
                      ),
                    if (_showRegistration)
                      _RegisterForm(
                        loading: isLoading,
                        onSubmit: controller.register,
                        onLogin: () => setState(() {
                          _showRegistration = false;
                        }),
                      )
                    else
                      _LoginForm(
                        loading: isLoading,
                        onSubmit: controller.login,
                        onRegister: () => setState(() {
                          _showRegistration = true;
                        }),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _LoginForm extends StatefulWidget {
  const _LoginForm({
    required this.loading,
    required this.onSubmit,
    required this.onRegister,
  });

  final bool loading;
  final Future<void> Function(LoginData data) onSubmit;
  final VoidCallback onRegister;

  @override
  State<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<_LoginForm> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hidePassword = true;
  bool _submitting = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || widget.loading || !_formKey.currentState!.validate()) {
      return;
    }
    setState(() => _submitting = true);
    try {
      await widget.onSubmit(
        LoginData(email: _email.text, password: _password.text),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _formKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: _email,
          enabled: !_submitting && !widget.loading,
          maxLength: 320,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          autofillHints: const [AutofillHints.email],
          decoration: const InputDecoration(
            labelText: 'E-mail',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.email_outlined),
          ),
          validator: (value) {
            final email = value?.trim() ?? '';
            if (!_isValidEmail(email)) {
              return 'Informe um e-mail válido.';
            }
            return null;
          },
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _password,
          enabled: !_submitting && !widget.loading,
          maxLength: 128,
          obscureText: _hidePassword,
          autofillHints: const [AutofillHints.password],
          decoration: InputDecoration(
            labelText: 'Senha',
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              tooltip: _hidePassword ? 'Mostrar senha' : 'Ocultar senha',
              onPressed: () => setState(() => _hidePassword = !_hidePassword),
              icon: Icon(
                _hidePassword ? Icons.visibility : Icons.visibility_off,
              ),
            ),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) return 'Informe sua senha.';
            if (value.length > 128) return 'A senha deve ter até 128 caracteres.';
            return null;
          },
          onFieldSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _submitting || widget.loading ? null : _submit,
          child: _submitting || widget.loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Entrar'),
        ),
        TextButton(
          onPressed: _submitting || widget.loading ? null : widget.onRegister,
          child: const Text('Criar conta'),
        ),
      ],
    ),
  );
}

class _RegisterForm extends StatefulWidget {
  const _RegisterForm({
    required this.loading,
    required this.onSubmit,
    required this.onLogin,
  });

  final bool loading;
  final Future<void> Function(RegisterData data) onSubmit;
  final VoidCallback onLogin;

  @override
  State<_RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<_RegisterForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  final _workshopName = TextEditingController();
  bool _hidePassword = true;
  bool _submitting = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    _workshopName.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || widget.loading || !_formKey.currentState!.validate()) {
      return;
    }
    setState(() => _submitting = true);
    try {
      await widget.onSubmit(
        RegisterData(
          name: _name.text,
          email: _email.text,
          password: _password.text,
          workshopName: _workshopName.text,
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final disabled = _submitting || widget.loading;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _textField(
            controller: _name,
            label: 'Seu nome',
            maxLength: 160,
            validator: (value) =>
                (value?.trim().length ?? 0) < 2 ? 'Informe seu nome.' : null,
          ),
          const SizedBox(height: 12),
          _textField(
            controller: _email,
            label: 'E-mail',
            maxLength: 320,
            keyboardType: TextInputType.emailAddress,
            validator: (value) => _isValidEmail(value?.trim() ?? '')
                ? null
                : 'Informe um e-mail válido.',
          ),
          const SizedBox(height: 12),
          _textField(
            controller: _workshopName,
            label: 'Nome do ateliê',
            maxLength: 160,
            validator: (value) => (value?.trim().length ?? 0) < 2
                ? 'Informe o nome do ateliê.'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _password,
            enabled: !disabled,
            maxLength: 128,
            obscureText: _hidePassword,
            decoration: InputDecoration(
              labelText: 'Senha',
              helperText: 'Use de 12 a 128 caracteres.',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                tooltip: _hidePassword ? 'Mostrar senha' : 'Ocultar senha',
                onPressed: () => setState(() => _hidePassword = !_hidePassword),
                icon: Icon(
                  _hidePassword ? Icons.visibility : Icons.visibility_off,
                ),
              ),
            ),
            validator: (value) {
              final length = value?.length ?? 0;
              if (length < 12 || length > 128) {
                return 'A senha deve ter entre 12 e 128 caracteres.';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _confirmation,
            enabled: !disabled,
            obscureText: _hidePassword,
            decoration: const InputDecoration(
              labelText: 'Confirmar senha',
              border: OutlineInputBorder(),
            ),
            validator: (value) =>
                value != _password.text ? 'As senhas não coincidem.' : null,
            onFieldSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: disabled ? null : _submit,
            child: _submitting || widget.loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Criar conta'),
          ),
          TextButton(
            onPressed: disabled ? null : widget.onLogin,
            child: const Text('Já tenho uma conta · Entrar'),
          ),
        ],
      ),
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    required String? Function(String?) validator,
    int? maxLength,
    TextInputType? keyboardType,
  }) => TextFormField(
    controller: controller,
    enabled: !_submitting && !widget.loading,
    maxLength: maxLength,
    keyboardType: keyboardType,
    autocorrect: keyboardType != TextInputType.emailAddress,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    validator: validator,
  );
}

bool _isValidEmail(String value) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({
    required this.message,
    required this.showRetry,
    required this.onRetry,
  });

  final String message;
  final bool showRetry;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Card(
      color: Theme.of(context).colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message),
            if (showRetry)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: onRetry,
                  child: const Text('Tentar novamente'),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
