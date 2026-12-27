import 'package:firebase_auth/firebase_auth.dart';

import '../domain/auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth);

  final FirebaseAuth _auth;

  @override
  bool get isAvailable => true;

  @override
  AppUser? get currentUser => switch (_auth.currentUser) {
    final user? => _toAppUser(user),
    null => null,
  };

  @override
  Future<AppUser> signIn({required String email, required String password}) {
    return _guard(() async {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return _toAppUser(credential.user!);
    });
  }

  @override
  Future<AppUser> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final user = await _guard(() async {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      return credential.user!;
    });
    try {
      await user.updateDisplayName(name);
    } on FirebaseAuthException {
      // A conta já existe. Falhar aqui mandaria o usuário refazer um cadastro
      // que deu certo; sem o nome, a tela mostra o e-mail.
    }
    return AppUser(uid: user.uid, name: name, email: user.email);
  }

  @override
  Future<void> sendPasswordReset(String email) {
    return _guard(() => _auth.sendPasswordResetEmail(email: email));
  }

  @override
  Future<void> signOut() => _guard(_auth.signOut);

  static AppUser _toAppUser(User user) =>
      AppUser(uid: user.uid, name: user.displayName, email: user.email);

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseAuthException catch (error) {
      throw AuthException(_failureFor(error.code));
    }
  }

  static AuthFailure _failureFor(String code) {
    return switch (code) {
      // Uma só mensagem para os três: dizer qual deles falhou revelaria quais
      // e-mails têm conta. O Firebase atual já devolve só `invalid-credential`.
      'invalid-credential' ||
      'user-not-found' ||
      'wrong-password' => AuthFailure.invalidCredentials,
      'invalid-email' => AuthFailure.invalidEmail,
      'email-already-in-use' => AuthFailure.emailInUse,
      'weak-password' => AuthFailure.weakPassword,
      'user-disabled' => AuthFailure.userDisabled,
      'too-many-requests' => AuthFailure.tooManyRequests,
      'network-request-failed' => AuthFailure.network,
      _ => AuthFailure.unknown,
    };
  }
}

/// Usado quando o Firebase não inicia: o app abre sem conta.
class UnavailableAuthRepository implements AuthRepository {
  const UnavailableAuthRepository();

  static const AuthException _unavailable = AuthException(
    AuthFailure.unavailable,
  );

  @override
  bool get isAvailable => false;

  @override
  AppUser? get currentUser => null;

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async => throw _unavailable;

  @override
  Future<AppUser> signUp({
    required String name,
    required String email,
    required String password,
  }) async => throw _unavailable;

  @override
  Future<void> sendPasswordReset(String email) async => throw _unavailable;

  @override
  Future<void> signOut() async {}
}
