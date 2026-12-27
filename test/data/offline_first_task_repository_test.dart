import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:to_do_list/data/local/task_local_store.dart';
import 'package:to_do_list/data/offline_first_task_repository.dart';
import 'package:to_do_list/data/remote/task_remote_store.dart';
import 'package:to_do_list/domain/task.dart';
import 'package:to_do_list/domain/task_repository.dart';

import '../support/fakes.dart';

void main() {
  late _FakeCloud cloud;
  late DateTime now;
  var lastId = 0;

  OfflineFirstTaskRepository repositoryOn(
    DatabaseFactory device, {
    TaskRemoteStore? remote,
  }) {
    final store = remote == null
        ? TaskLocalStore.guest(device)
        : TaskLocalStore.account(device, 'ana');
    addTearDown(store.close);
    return OfflineFirstTaskRepository(
      store,
      remote: remote,
      now: () => now,
      newId: () => 'id-${++lastId}',
    );
  }

  Future<List<String>> titles(TaskRepository repository) async =>
      (await repository.loadTasks()).map((task) => task.title).toList()..sort();

  setUp(() {
    cloud = _FakeCloud();
    now = at(0);
    lastId = 0;
  });

  group('dois aparelhos na mesma conta', () {
    late OfflineFirstTaskRepository phone;
    late OfflineFirstTaskRepository tablet;

    setUp(() {
      phone = repositoryOn(newDevice(), remote: cloud);
      tablet = repositoryOn(newDevice(), remote: cloud);
    });

    test('tarefas criadas sem conexão nos dois não se sobrescrevem', () async {
      await phone.createAll(const [TaskDraft(title: 'No celular')]);
      await tablet.createAll(const [TaskDraft(title: 'No tablet')]);

      await phone.sync();
      await tablet.sync();
      await phone.sync();

      expect(await titles(phone), ['No celular', 'No tablet']);
      expect(await titles(tablet), ['No celular', 'No tablet']);
      expect(await phone.countPending(), 0);
    });

    test('vence a última edição, qualquer que seja a ordem de envio', () async {
      await phone.createAll(const [TaskDraft(title: 'Original')]);
      await phone.sync();
      await tablet.sync();

      now = at(1);
      final onPhone = (await phone.loadTasks()).single;
      await phone.update(onPhone.copyWith(title: 'Celular'));
      now = at(2);
      final onTablet = (await tablet.loadTasks()).single;
      await tablet.update(onTablet.copyWith(title: 'Tablet'));

      await tablet.sync();
      await phone.sync();

      expect(await titles(phone), ['Tablet']);
      expect(cloud.documents.values.single.title, 'Tablet');
    });

    test('exclusão chega ao outro aparelho e não volta', () async {
      await phone.createAll(const [TaskDraft(title: 'Apagar')]);
      await phone.sync();
      await tablet.sync();

      now = at(1);
      await phone.delete((await phone.loadTasks()).single);
      await phone.sync();
      await tablet.sync();
      await phone.sync();

      expect(await titles(tablet), isEmpty);
      expect(await titles(phone), isEmpty);
      expect(cloud.documents.values.single.title, isEmpty);
    });

    test('desfazer a exclusão depois de sincronizar', () async {
      await phone.createAll(const [TaskDraft(title: 'Fica')]);
      final original = (await phone.loadTasks()).single;
      now = at(1);
      await phone.delete(original);
      await phone.sync();
      now = at(2);
      await phone.update(original);
      await phone.sync();
      await tablet.sync();

      expect(await titles(tablet), ['Fica']);
    });
  });

  test(
    'falha de rede mantém tudo pendente e a próxima tentativa envia',
    () async {
      final repository = repositoryOn(newDevice(), remote: cloud);
      await repository.createAll(const [TaskDraft(title: 'Sem rede')]);

      cloud.failure = const SyncException(SyncFailure.offline);
      await expectLater(repository.sync(), throwsA(isA<SyncException>()));
      expect(await repository.countPending(), 1);
      expect(await titles(repository), ['Sem rede']);

      cloud.failure = null;
      await repository.sync();
      expect(await repository.countPending(), 0);
      expect(cloud.documents, hasLength(1));
    },
  );

  test('falha no segundo lote não reenvia o primeiro', () async {
    final repository = repositoryOn(newDevice(), remote: cloud);
    await repository.createAll([
      for (var i = 0; i < 5; i++) TaskDraft(title: 'Tarefa $i'),
    ]);

    cloud.failAfterPushes = 1;
    await expectLater(repository.sync(), throwsA(isA<SyncException>()));
    expect(await repository.countPending(), 3);

    cloud.failAfterPushes = null;
    await repository.sync();
    expect(await repository.countPending(), 0);
    expect(cloud.batchSizes, [2, 2, 1]);
  });

  test('edição durante o envio segue pendente até a próxima vez', () async {
    final repository = repositoryOn(newDevice(), remote: cloud);
    await repository.createAll(const [TaskDraft(title: 'Antes')]);
    final task = (await repository.loadTasks()).single;

    cloud.onPush = () async {
      cloud.onPush = null;
      now = at(1);
      await repository.update(task.copyWith(title: 'Depois'));
    };
    await repository.sync();
    expect(await repository.countPending(), 1);

    await repository.sync();
    expect(cloud.documents.values.single.title, 'Depois');
  });

  test('refaz a rodada se a nuvem mudar entre a leitura e o envio', () async {
    final repository = repositoryOn(newDevice(), remote: cloud);
    await repository.createAll(const [TaskDraft(title: 'Minha')]);
    final id = (await repository.loadTasks()).single.id;

    cloud.onPush = () async {
      cloud.onPush = null;
      cloud.documents[id] = task(id, title: 'Outra', updatedAt: at(9));
    };
    await repository.sync();

    expect(await titles(repository), ['Outra']);
    expect(await repository.countPending(), 0);
  });

  test('chamadas simultâneas compartilham a sincronização', () async {
    final repository = repositoryOn(newDevice(), remote: cloud);
    await Future.wait([repository.sync(), repository.sync()]);

    expect(cloud.fetches, 1);
  });

  test('não toca em documento ilegível da nuvem', () async {
    cloud.unreadableIds = {'1'};
    final repository = repositoryOn(newDevice(), remote: cloud);
    await repository.adopt([task('1'), task('2')]);

    final result = await repository.sync();

    expect(result.unreadableDocuments, 1);
    expect(cloud.documents.keys, ['2']);
    expect(await repository.countPending(), 1);
  });

  group('sem conta', () {
    test('nada fica pendente e a exclusão é definitiva', () async {
      final guest = repositoryOn(newDevice());
      await guest.createAll(const [TaskDraft(title: 'Local')]);
      expect(guest.canSync, isFalse);
      expect(await guest.countPending(), 0);

      await guest.delete((await guest.loadTasks()).single);
      expect(await guest.loadTasks(), isEmpty);
    });

    test('levar as tarefas para a conta duas vezes não duplica', () async {
      final device = newDevice();
      final guest = repositoryOn(device);
      final account = repositoryOn(device, remote: cloud);
      await guest.createAll(const [
        TaskDraft(title: 'Um'),
        TaskDraft(title: 'Dois'),
      ]);

      final tasks = await guest.loadTasks();
      await account.adopt(tasks);
      await account.adopt(tasks);
      await account.sync();

      expect(await titles(account), ['Dois', 'Um']);
      expect(cloud.documents, hasLength(2));
      expect(await titles(guest), ['Dois', 'Um']);
    });
  });
}

/// Nuvem em memória com as mesmas regras do Firestore usadas pelo app: envio
/// atômico e recusa de versão mais antiga.
class _FakeCloud implements TaskRemoteStore {
  final Map<String, Task> documents = {};
  final List<int> batchSizes = [];
  Set<String> unreadableIds = {};
  SyncException? failure;
  int? failAfterPushes;
  int fetches = 0;

  /// Roda antes de o envio ser aplicado.
  Future<void> Function()? onPush;

  @override
  int get maxBatchSize => 2;

  @override
  Future<RemoteTasks> fetchAll() async {
    if (failure case final failure?) throw failure;
    fetches++;
    return RemoteTasks(documents.values.toList(), unreadableIds: unreadableIds);
  }

  @override
  Future<List<Task>> push(List<Task> tasks) async {
    if (failAfterPushes == batchSizes.length) {
      throw const SyncException(SyncFailure.offline);
    }
    await onPush?.call();
    final accepted = tasks.where((task) {
      final current = documents[task.id];
      return current == null || !current.updatedAt.isAfter(task.updatedAt);
    }).toList();
    for (final task in accepted) {
      documents[task.id] = task;
    }
    batchSizes.add(tasks.length);
    return accepted;
  }
}
