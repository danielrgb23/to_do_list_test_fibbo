class AppUser {
  const AppUser({required this.uid, this.name, this.email});

  final String uid;
  final String? name;
  final String? email;
}

/// Conta do usuário. Os métodos lançam [AuthException].
abstract interface class AuthRepository {
  /// `false` quando o Firebase não iniciou. O app segue no modo sem conta.
  bool get isAvailable;

  AppUser? get currentUser;

  Future<AppUser> signIn({required String email, required String password});

  Future<AppUser> signUp({
    required String name,
    required String email,
    required String password,
  });

  Future<void> sendPasswordReset(String email);

  Future<void> signOut();
}

enum AuthFailure {
  invalidCredentials('E-mail ou senha incorretos.'),
  invalidEmail('O e-mail informado não é válido.'),
  emailInUse('Já existe uma conta com esse e-mail.'),
  weakPassword('Escolha uma senha mais forte, com pelo menos 6 caracteres.'),
  userDisabled('Esta conta foi desativada.'),
  tooManyRequests('Muitas tentativas. Aguarde um pouco e tente de novo.'),
  network('Sem conexão. Verifique a internet e tente de novo.'),
  unavailable(
    'O login está indisponível neste aparelho. '
    'Você pode continuar usando o app sem conta.',
  ),
  unknown('Não foi possível concluir. Tente de novo.');

  const AuthFailure(this.message);

  final String message;
}

class AuthException implements Exception {
  const AuthException(this.failure);

  final AuthFailure failure;

  @override
  String toString() => 'AuthException($failure)';
}
