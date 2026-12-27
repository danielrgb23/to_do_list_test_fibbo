import 'package:flutter_test/flutter_test.dart';
import 'package:to_do_list/domain/task.dart';
import 'package:to_do_list/domain/task_repository.dart';
import 'package:to_do_list/presentation/providers/task_provider.dart';

import '../support/fakes.dart';

void main() {
  late FakeTaskRepository guest;
  late FakeTaskRepository account;
  late TaskProvider provider;

  setUp(() {
    guest = FakeTaskRepository(
      tasks: [
        task('1', title: 'Pendente', priority: TaskPriority.high),
        task('2', title: 'Pronta', isCompleted: true),
      ],
    );
    account = FakeTaskRepository(canSync: true);
    provider = TaskProvider(
      guestTasks: guest,
      accountTasks: (_) => account,
      autoSyncDelay: const Duration(milliseconds: 20),
    );
    addTearDown(provider.dispose);
  });

  group('sem conta', () {
    setUp(() => provider.openAccount(null));

    test('separa pendentes e concluídas', () {
      expect(provider.status, LoadStatus.ready);
      expect(provider.pendingTasks.single.title, 'Pendente');
      expect(provider.completedTasks.single.title, 'Pronta');
    });

    test('Deve adicionar uma nova tarefa', () async {
      await provider.addAll(const [TaskDraft(title: 'Nova')]);

      expect(guest.stored, hasLength(3));
      expect(provider.pendingTasks.map((task) => task.title), [
        'Pendente',
        'Nova',
      ]);
    });

    test('Deve atualizar uma tarefa existente', () async {
      final task = provider.pendingTasks.single;
      await provider.updateTask(task.copyWith(isCompleted: true));

      expect(guest.stored['1']!.isCompleted, isTrue);
      expect(provider.pendingTasks, isEmpty);
      expect(provider.completedTasks, hasLength(2));
    });

    test('Deve excluir uma tarefa', () async {
      await provider.deleteTask(provider.pendingTasks.single);

      expect(provider.pendingTasks, isEmpty);
    });

    test('falha ao gravar chega a quem chamou e a lista não muda', () async {
      guest.writeError = StateError('disco cheio');

      await expectLater(
        provider.addAll(const [TaskDraft(title: 'Nova')]),
        throwsStateError,
      );
      expect(provider.pendingTasks, hasLength(1));
    });

    test('nada é sincronizado', () async {
      await provider.sync();

      expect(provider.syncStatus, SyncStatus.idle);
      expect(await provider.closeAccount(), 0);
      expect(guest.stored, hasLength(2));
    });
  });

  group('na conta', () {
    test('sincroniza ao abrir e mostra o resultado', () async {
      await provider.openAccount('ana');
      await pumpEventQueue();

      expect(account.syncCalls, 1);
      expect(provider.syncStatus, SyncStatus.done);
    });

    test('junta alterações seguidas em uma sincronização', () async {
      await provider.openAccount('ana');
      await pumpEventQueue();

      await provider.addAll(const [TaskDraft(title: 'Um')]);
      await provider.addAll(const [TaskDraft(title: 'Dois')]);
      expect(provider.pendingCount, 2);
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(account.syncCalls, 2);
      expect(provider.pendingCount, 0);
    });

    test('sem conexão, as tarefas continuam na tela com um aviso', () async {
      account
        ..stored['a'] = task('a')
        ..syncError = const SyncException(SyncFailure.offline);
      await provider.openAccount('ana');
      await pumpEventQueue();

      expect(provider.pendingTasks, hasLength(1));
      expect(provider.syncStatus, SyncStatus.failed);
      expect(provider.syncFailure, SyncFailure.offline);
    });

    test('sair depois de enviar tudo apaga a cópia local', () async {
      await provider.openAccount('ana');
      await provider.addAll(const [TaskDraft(title: 'Um')]);

      expect(await provider.closeAccount(), 0);
      expect(account.stored, isEmpty);
    });

    test('sair sem conexão não apaga o que falta enviar', () async {
      account.syncError = const SyncException(SyncFailure.offline);
      await provider.openAccount('ana');
      await provider.addAll(const [TaskDraft(title: 'Um')]);

      expect(await provider.closeAccount(), 1);
      expect(account.stored, hasLength(1));
    });
  });

  group('tarefas criadas antes do login', () {
    test('não somem nem entram sozinhas na conta', () async {
      await provider.openAccount('ana');

      expect(provider.guestTaskCount, 2);
      expect(account.stored, isEmpty);
      expect(guest.stored, hasLength(2));
    });

    test('vão para a conta quando o usuário pede', () async {
      await provider.openAccount('ana');
      await provider.importGuestTasks();

      expect(account.stored.keys, unorderedEquals(['1', '2']));
      expect(guest.stored, isEmpty);
      expect(provider.guestTaskCount, 0);
    });

    test('continuam sem conta se a gravação falhar', () async {
      await provider.openAccount('ana');
      account.writeError = StateError('disco cheio');

      await expectLater(provider.importGuestTasks(), throwsStateError);
      expect(guest.stored, hasLength(2));
    });
  });
}
