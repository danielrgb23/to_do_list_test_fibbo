import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../domain/auth_repository.dart';
import '../providers/session_provider.dart';
import '../widgets/feedback.dart';

/// Login e cadastro. É a tela inicial de quem ainda não entrou e também abre
/// por cima da lista, a partir do modo sem conta.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static const int _minPasswordLength = 6;

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();

  bool _isSigningUp = false;
  bool _isLoading = false;
  bool _hidesPassword = true;

  /// Erro da última tentativa. Fica na tela, junto do formulário.
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isLoading || !_formKey.currentState!.validate()) return;
    final session = context.read<SessionProvider>();
    final navigator = Navigator.of(context);
    final email = _email.text.trim();
    final password = _password.text;

    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      if (_isSigningUp) {
        await session.signUp(
          name: _name.text.trim(),
          email: email,
          password: password,
        );
      } else {
        await session.signIn(email: email, password: password);
      }
      navigator.popUntil((route) => route.isFirst);
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = error.failure.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _toggleMode() {
    setState(() {
      _isSigningUp = !_isSigningUp;
      _error = null;
      _confirmation.clear();
    });
  }

  void _continueWithoutAccount() {
    context.read<SessionProvider>().continueWithoutAccount();
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = _error;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 16,
                    children: [
                      Text(
                        _isSigningUp ? 'Criar conta' : 'Entrar',
                        style: theme.textTheme.headlineMedium,
                      ),
                      const Text(
                        'A conta serve para guardar suas tarefas na nuvem e '
                        'usá-las em mais de um aparelho.',
                      ),
                      if (_isSigningUp)
                        TextFormField(
                          controller: _name,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.name],
                          decoration: const InputDecoration(labelText: 'Nome'),
                          validator: (value) => (value ?? '').trim().isEmpty
                              ? 'Informe o seu nome'
                              : null,
                        ),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        autofillHints: const [AutofillHints.email],
                        decoration: const InputDecoration(labelText: 'E-mail'),
                        validator: _validateEmail,
                      ),
                      TextFormField(
                        controller: _password,
                        obscureText: _hidesPassword,
                        autofillHints: [
                          if (_isSigningUp)
                            AutofillHints.newPassword
                          else
                            AutofillHints.password,
                        ],
                        onFieldSubmitted: _isSigningUp
                            ? null
                            : (_) => unawaited(_submit()),
                        decoration: InputDecoration(
                          labelText: 'Senha',
                          suffixIcon: IconButton(
                            tooltip: _hidesPassword
                                ? 'Mostrar senha'
                                : 'Ocultar senha',
                            onPressed: () => setState(
                              () => _hidesPassword = !_hidesPassword,
                            ),
                            icon: Icon(
                              _hidesPassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: _validatePassword,
                      ),
                      if (_isSigningUp)
                        TextFormField(
                          controller: _confirmation,
                          obscureText: _hidesPassword,
                          onFieldSubmitted: (_) => unawaited(_submit()),
                          decoration: const InputDecoration(
                            labelText: 'Confirme a senha',
                          ),
                          validator: (value) => value != _password.text
                              ? 'As senhas não são iguais'
                              : null,
                        ),
                      if (error != null)
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            error,
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                        ),
                      FilledButton(
                        onPressed: _isLoading ? null : _submit,
                        child: _isLoading
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  semanticsLabel: 'Aguarde',
                                ),
                              )
                            : Text(_isSigningUp ? 'Criar conta' : 'Entrar'),
                      ),
                      if (!_isSigningUp)
                        TextButton(
                          onPressed: _isLoading ? null : _openPasswordReset,
                          child: const Text('Esqueci minha senha'),
                        ),
                      TextButton(
                        onPressed: _isLoading ? null : _toggleMode,
                        child: Text(
                          _isSigningUp
                              ? 'Já tenho uma conta'
                              : 'Ainda não tenho conta',
                        ),
                      ),
                      OutlinedButton(
                        onPressed: _isLoading ? null : _continueWithoutAccount,
                        child: const Text('Continuar sem conta'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String? _validateEmail(String? value) {
    final isValid = RegExp(
      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
    ).hasMatch((value ?? '').trim());
    return isValid ? null : 'Informe um e-mail válido';
  }

  String? _validatePassword(String? value) {
    final length = (value ?? '').length;
    if (length == 0) return 'Informe a senha';
    // No login não há o que validar: a conta pode ser de antes da regra.
    if (_isSigningUp && length < _minPasswordLength) {
      return 'Use pelo menos $_minPasswordLength caracteres';
    }
    return null;
  }

  Future<void> _openPasswordReset() async {
    final session = context.read<SessionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final email = await showDialog<String>(
      context: context,
      builder: (_) => _PasswordResetDialog(initialEmail: _email.text.trim()),
    );
    if (email == null) return;
    try {
      await session.sendPasswordReset(email);
      messenger.showMessage(
        'Se houver uma conta com esse e-mail, o link de redefinição chega '
        'em instantes.',
      );
    } on AuthException catch (error) {
      messenger.showMessage(error.failure.message);
    }
  }
}

class _PasswordResetDialog extends StatefulWidget {
  const _PasswordResetDialog({required this.initialEmail});

  final String initialEmail;

  @override
  State<_PasswordResetDialog> createState() => _PasswordResetDialogState();
}

class _PasswordResetDialogState extends State<_PasswordResetDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Redefinir senha'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _email,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: const InputDecoration(labelText: 'E-mail da conta'),
          validator: _AuthScreenState._validateEmail,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              Navigator.pop(context, _email.text.trim());
            }
          },
          child: const Text('Enviar link'),
        ),
      ],
    );
  }
}
