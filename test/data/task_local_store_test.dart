import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:to_do_list/data/local/task_local_store.dart';
import 'package:to_do_list/domain/task.dart';
import 'package:to_do_list/domain/task_merge.dart';

import '../support/fakes.dart';

void main() {
  late DatabaseFactory databases;
  late TaskLocalStore store;

  setUp(() {
    databases = newDevice();
    store = TaskLocalStore.account(databases, 'ana');
    addTearDown(store.close);
  });

  test('Deve inicializar o banco de dados corretamente', () async {
    expect(await store.readVisible(), isEmpty);

    final path = p.join(await databases.getDatabasesPath(), 'ana-tasks.db');
    expect(await databases.databaseExists(path), isTrue);
  });

  test('Deve adicionar uma tarefa e recuperá-la', () async {
    await store.insertAll([
      task(
        'a',
        title: 'Pagar a luz',
        priority: TaskPriority.high,
        dueDate: DateTime(2026, 12, 31),
      ),
    ]);

    final saved = (await store.readVisible()).single;
    expect(saved.title, 'Pagar a luz');
    expect(saved.priority, TaskPriority.high);
    expect(saved.dueDate, DateTime(2026, 12, 31));
    expect(saved.createdAt, at(0));
  });

  test('Deve atualizar uma tarefa existente', () async {
    await store.insertAll([task('a')]);
    await store.saveEdit(
      task('a', title: 'Outro título', isCompleted: true),
      now: at(1),
    );

    final saved = (await store.readVisible()).single;
    expect(saved.title, 'Outro título');
    expect(saved.isCompleted, isTrue);
    expect(saved.updatedAt, at(1));
  });

  test('Deve alternar a visibilidade de uma tarefa', () async {
    await store.insertAll([task('a')]);

    await store.saveEdit(task('a', isDeleted: true), now: at(1));
    expect(await store.readVisible(), isEmpty);

    await store.saveEdit(task('a'), now: at(2));
    expect(await store.readVisible(), hasLength(1));
  });

  test('Deve deletar uma tarefa corretamente', () async {
    await store.insertAll([task('a'), task('b')]);
    await store.remove('a');

    expect((await store.readVisible()).single.id, 'b');
  });

  test('Deve limpar dados locais', () async {
    await store.insertAll([task('a'), task('b')]);
    await store.clear();

    expect(await store.readVisible(), isEmpty);
    expect(await store.countPending(), 0);
  });

  test('a edição vence mesmo com o relógio do aparelho atrasado', () async {
    await store.insertAll([task('a', updatedAt: at(30))]);
    await store.saveEdit(task('a', title: 'Editada'), now: at(1));

    final saved = (await store.readVisible()).single;
    expect(saved.updatedAt.isAfter(at(30)), isTrue);
  });

  test('edição feita durante o envio continua pendente', () async {
    await store.insertAll([task('a')]);
    final sent = await store.readPending();
    await store.saveEdit(task('a', title: 'Editada'), now: at(1));

    await store.markSynced(sent);
    expect(await store.countPending(), 1);

    await store.markSynced(await store.readPending());
    expect(await store.countPending(), 0);
  });

  test('grava o plano de sincronização', () async {
    await store.insertAll([task('a')]);
    await store.merge((local) {
      expect(local.single.id, 'a');
      return MergePlan(synced: [task('b')], pending: [task('c')]);
    });

    expect(
      (await store.readVisible()).map((task) => task.id),
      unorderedEquals(['a', 'b', 'c']),
    );
    expect(
      (await store.readPending()).map((task) => task.id),
      unorderedEquals(['a', 'c']),
    );
  });

  group('migração do banco da versão 6', () {
    Future<void> createLegacyDatabase(String fileName) async {
      final db = await databases.openDatabase(
        p.join(await databases.getDatabasesPath(), fileName),
        options: OpenDatabaseOptions(
          version: 6,
          // Esquema copiado do código anterior.
          onCreate: (db, _) => db.execute('''
            CREATE TABLE tasks (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              title TEXT,
              description TEXT,
              priority TEXT,
              isCompleted INTEGER,
              isView INTEGER,
              userId TEXT
            )
          '''),
        ),
      );
      Future<void> insert(
        String title,
        String priority, {
        int isCompleted = 0,
        int isView = 1,
        String? userId,
      }) {
        return db.insert('tasks', {
          'title': title,
          'description': userId == null ? null : 'Detalhes',
          'priority': priority,
          'isCompleted': isCompleted,
          'isView': isView,
          'userId': userId,
        });
      }

      await insert('Alta', 'Alta', userId: 'ana');
      await insert('Média concluída', 'Media', isCompleted: 1, userId: 'ana');
      // A tela de edição antiga gravava sem userId.
      await insert('Editada', 'Baixa');
      await insert('Excluída', 'Alta', isView: 0, userId: 'ana');
      await db.close();
    }

    test('preserva as tarefas da conta e o id usado na nuvem', () async {
      await createLegacyDatabase('ana-tasks.db');

      final tasks = await store.readVisible();
      expect(
        {for (final task in tasks) task.id: task.title},
        {'1': 'Alta', '2': 'Média concluída', '3': 'Editada'},
      );
      expect(tasks.map((task) => task.priority), [
        TaskPriority.high,
        TaskPriority.medium,
        TaskPriority.low,
      ]);
      expect(tasks.map((task) => task.isCompleted), [false, true, false]);
      expect(tasks.map((task) => task.description), [
        'Detalhes',
        'Detalhes',
        '',
      ]);
      expect(tasks.every((task) => !task.hasKnownUpdate), isTrue);
    });

    test('mantém a exclusão e marca tudo para envio', () async {
      await createLegacyDatabase('ana-tasks.db');

      final pending = await store.readPending();
      expect(pending, hasLength(4));
      expect(pending.singleWhere((task) => task.isDeleted).id, '4');
    });

    test('dá ids únicos às tarefas criadas sem conta', () async {
      await createLegacyDatabase('guest-tasks.db');
      final guest = TaskLocalStore.guest(databases);
      addTearDown(guest.close);

      final tasks = await guest.readVisible();
      expect(tasks.map((task) => task.title), [
        'Alta',
        'Média concluída',
        'Editada',
      ]);
      expect(tasks.map((task) => task.id.length).toSet(), {36});
    });

    test('roda uma vez só', () async {
      await createLegacyDatabase('ana-tasks.db');
      await store.readVisible();
      await store.saveEdit(task('1', title: 'Depois'), now: at(1));
      await store.close();

      final reopened = TaskLocalStore.account(databases, 'ana');
      addTearDown(reopened.close);
      final tasks = await reopened.readVisible();
      expect(tasks, hasLength(3));
      expect(tasks.singleWhere((task) => task.id == '1').title, 'Depois');
    });
  });
}
