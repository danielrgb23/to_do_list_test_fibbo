import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:to_do_list/data/remote/firestore_task_store.dart';
import 'package:to_do_list/domain/task_repository.dart';

import '../support/fakes.dart';

void main() {
  test('grava em users/{uid}/tasks e lê de volta', () async {
    final firestore = FakeFirebaseFirestore();
    final store = FirestoreTaskStore(firestore, uid: 'ana');

    final accepted = await store.push([task('a'), task('b')]);
    await pumpEventQueue();

    expect(accepted, hasLength(2));
    final document = await firestore.doc('users/ana/tasks/a').get();
    expect(document.data()!['title'], 'Tarefa a');
    expect((await store.fetchAll()).tasks, hasLength(2));
  });

  test('não sobrescreve tarefa que outro aparelho atualizou', () async {
    final store = FirestoreTaskStore(FakeFirebaseFirestore(), uid: 'ana');
    await store.push([task('a', title: 'Nova', updatedAt: at(5))]);
    await pumpEventQueue();

    final accepted = await store.push([
      task('a', title: 'Velha', updatedAt: at(1)),
      task('b'),
    ]);
    await pumpEventQueue();

    expect(accepted.single.id, 'b');
    final titles = (await store.fetchAll()).tasks.map((task) => task.title);
    expect(titles, unorderedEquals(['Nova', 'Tarefa b']));
  });

  test('separa os documentos ilegíveis', () async {
    final firestore = FakeFirebaseFirestore();
    await firestore.doc('users/ana/tasks/ruim').set({'title': 42});
    final store = FirestoreTaskStore(firestore, uid: 'ana');
    await store.push([task('a')]);
    await pumpEventQueue();

    final result = await store.fetchAll();
    expect(result.tasks.single.id, 'a');
    expect(result.unreadableIds, {'ruim'});
  });

  for (final (code, failure) in [
    ('unavailable', SyncFailure.offline),
    ('permission-denied', SyncFailure.permissionDenied),
    ('internal', SyncFailure.unknown),
  ]) {
    test('traduz o erro "$code" do Firestore', () {
      final store = FirestoreTaskStore(_FailingFirestore(code), uid: 'ana');

      expect(
        store.push([task('a')]),
        throwsA(
          isA<SyncException>().having((e) => e.failure, 'failure', failure),
        ),
      );
    });
  }
}

class _FailingFirestore extends FakeFirebaseFirestore {
  _FailingFirestore(this.code);

  final String code;

  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async => throw FirebaseException(plugin: 'cloud_firestore', code: code);
}
