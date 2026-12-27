import 'package:flutter/foundation.dart';

import '../../domain/auth_repository.dart';
import 'task_provider.dart';

/// Quem está usando o app. Mantém [TaskProvider] na lista certa.
class SessionProvider extends ChangeNotifier {
  SessionProvider({required this._auth, required this._tasks});

  final AuthRepository _auth;
  final TaskProvider _tasks;

  AppUser? _user;
  bool _usesWithoutAccount = false;

  AppUser? get user => _user;

  /// `false` quando o Firebase não iniciou.
  bool get isCloudAvailable => _auth.isAvailable;

  /// Se a tela inicial deve ser a lista de tarefas, e não a de login.
  bool get isInside => _user != null || _usesWithoutAccount;

  /// Retoma a sessão salva. Sem Firebase não há login a oferecer, então o app
  /// abre direto na lista.
  Future<void> start() {
    _user = _auth.currentUser;
    _usesWithoutAccount = !_auth.isAvailable;
    return _tasks.openAccount(_user?.uid);
  }

  void continueWithoutAccount() {
    _usesWithoutAccount = true;
    notifyListeners();
  }

  /// Lança [AuthException].
  Future<void> signIn({required String email, required String password}) async {
    await _enter(await _auth.signIn(email: email, password: password));
  }

  /// Lança [AuthException].
  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    await _enter(
      await _auth.signUp(name: name, email: email, password: password),
    );
  }

  /// Lança [AuthException].
  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordReset(email);

  /// Sai da conta e devolve quantas alterações ficaram guardadas no aparelho
  /// por não terem sido enviadas. Lança [AuthException].
  Future<int> signOut() async {
    final pending = await _tasks.closeAccount();
    await _auth.signOut();
    _user = null;
    _usesWithoutAccount = false;
    await _tasks.openAccount(null);
    notifyListeners();
    return pending;
  }

  Future<void> _enter(AppUser user) async {
    _user = user;
    await _tasks.openAccount(user.uid);
    notifyListeners();
  }
}
