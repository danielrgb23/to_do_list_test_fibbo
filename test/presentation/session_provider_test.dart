import 'package:flutter_test/flutter_test.dart';
import 'package:to_do_list/domain/auth_repository.dart';
import 'package:to_do_list/domain/task_repository.dart';
import 'package:to_do_list/presentation/providers/session_provider.dart';
import 'package:to_do_list/presentation/providers/task_provider.dart';

import '../support/fakes.dart';

void main() {
  late FakeTaskRepository account;

  (SessionProvider, TaskProvider) build(FakeAuthRepository auth) {
    account = FakeTaskRepository(canSync: true, tasks: [task('da-conta')]);
    final tasks = TaskProvider(
      guestTasks: FakeTaskRepository(tasks: [task('local')]),
      accountTasks: (_) => account,
    );
    final session = SessionProvider(auth: auth, tasks: tasks);
    addTearDown(tasks.dispose);
    addTearDown(session.dispose);
    return (session, tasks);
  }

  test('sem sessão salva, começa pelo login', () async {
    final (session, _) = build(FakeAuthRepository());
    await session.start();

    expect(session.isInside, isFalse);
    session.continueWithoutAccount();
    expect(session.isInside, isTrue);
  });

  test('sem Firebase, abre direto na lista local', () async {
    final (session, tasks) = build(FakeAuthRepository(isAvailable: false));
    await session.start();

    expect(session.isInside, isTrue);
    expect(session.isCloudAvailable, isFalse);
    expect(tasks.pendingTasks.single.id, 'local');
  });

  test('retoma a sessão salva com as tarefas da conta', () async {
    final (session, tasks) = build(
      FakeAuthRepository(currentUser: FakeAuthRepository.ana),
    );
    await session.start();

    expect(session.isInside, isTrue);
    expect(tasks.pendingTasks.single.id, 'da-conta');
  });

  test('entrar troca a lista; falhar não muda nada', () async {
    final auth = FakeAuthRepository()..failure = AuthFailure.network;
    final (session, tasks) = build(auth);
    await session.start();

    await expectLater(
      session.signIn(email: 'ana@example.com', password: 'x'),
      throwsA(isA<AuthException>()),
    );
    expect(session.user, isNull);
    expect(tasks.pendingTasks.single.id, 'local');

    auth.failure = null;
    await session.signIn(email: 'ana@example.com', password: 'x');
    expect(session.user?.uid, 'ana');
    expect(tasks.pendingTasks.single.id, 'da-conta');
  });

  test('sair volta ao login e informa o que não foi enviado', () async {
    final (session, tasks) = build(
      FakeAuthRepository(currentUser: FakeAuthRepository.ana),
    );
    account
      ..pending = 2
      ..syncError = const SyncException(SyncFailure.offline);
    await session.start();

    expect(await session.signOut(), 2);
    expect(session.isInside, isFalse);
    expect(tasks.isGuest, isTrue);
    expect(account.stored, hasLength(1));
  });
}
