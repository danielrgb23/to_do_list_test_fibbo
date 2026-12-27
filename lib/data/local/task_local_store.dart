import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../domain/calendar_date.dart';
import '../../domain/task.dart';
import '../../domain/task_merge.dart';

const int _schemaVersion = 7;
const String _table = 'tasks';

/// Banco SQLite de um escopo: o modo sem conta ou uma conta.
///
/// Cada escopo tem o seu arquivo. Os nomes são os mesmos das versões antigas,
/// senão a atualização do app esconderia as tarefas já criadas.
class TaskLocalStore {
  TaskLocalStore.guest(DatabaseFactory factory)
    : this._(factory, fileName: 'guest-tasks.db', keepLegacyIds: false);

  TaskLocalStore.account(DatabaseFactory factory, String uid)
    : this._(factory, fileName: '$uid-tasks.db', keepLegacyIds: true);

  TaskLocalStore._(
    this._factory, {
    required this._fileName,
    required this._keepLegacyIds,
  });

  final DatabaseFactory _factory;
  final String _fileName;

  /// Na conta, o id numérico antigo é também o id do documento na nuvem, então
  /// precisa ser mantido. No modo sem conta ele colidiria com o de uma tarefa
  /// da conta na hora de juntar as duas listas.
  final bool _keepLegacyIds;

  Future<Database>? _database;

  Future<Database> _open() async {
    final opening = _database ??= _openDatabase();
    try {
      return await opening;
    } on Object {
      // Permite tentar de novo em vez de guardar a falha para sempre.
      _database = null;
      rethrow;
    }
  }

  Future<Database> _openDatabase() async {
    final path = p.join(await _factory.getDatabasesPath(), _fileName);
    return _factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: _schemaVersion,
        // O sqflite roda os dois dentro de uma transação: se a migração
        // falhar, o banco antigo continua intacto.
        onCreate: (db, _) => _createTable(db),
        onUpgrade: (db, oldVersion, _) => _migrateLegacyTable(db),
      ),
    );
  }

  static Future<void> _createTable(DatabaseExecutor db) {
    return db.execute('''
      CREATE TABLE $_table (
        id TEXT PRIMARY KEY NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        priority TEXT NOT NULL,
        isCompleted INTEGER NOT NULL,
        isDeleted INTEGER NOT NULL,
        dueDate TEXT,
        createdAt INTEGER NOT NULL,
        updatedAt INTEGER NOT NULL,
        isDirty INTEGER NOT NULL
      )
    ''');
  }

  /// Versões 1 a 6: id numérico, prioridade em português e `isView = 0` para
  /// tarefa excluída. Todas as linhas são mantidas, inclusive as que a edição
  /// antiga deixava sem `userId` e que por isso ficavam fora do backup.
  Future<void> _migrateLegacyTable(Database db) async {
    final rows = await db.query(_table, orderBy: 'id');
    await db.execute('DROP TABLE $_table');
    await _createTable(db);

    final migratedAt = DateTime.now();
    for (final (index, row) in rows.indexed) {
      final title = (row['title'] as String?)?.trim() ?? '';
      final task = Task(
        id: _keepLegacyIds ? '${row['id']}' : const Uuid().v4(),
        title: title.isEmpty ? 'Sem título' : title,
        description: row['description'] as String? ?? '',
        priority: TaskPriority.parse(row['priority']),
        isCompleted: row['isCompleted'] == 1,
        isDeleted: row['isView'] == 0,
        // Um milissegundo a mais por linha preserva a ordem de criação.
        createdAt: migratedAt.add(Duration(milliseconds: index)),
        updatedAt: Task.unknownUpdate,
      );
      await db.insert(_table, _toRow(task, isDirty: true));
    }
  }

  Future<List<Task>> readVisible() async {
    final db = await _open();
    final rows = await db.query(_table, where: 'isDeleted = 0');
    return rows.map(_fromRow).toList();
  }

  Future<List<Task>> readPending() async {
    final db = await _open();
    final rows = await db.query(_table, where: 'isDirty = 1');
    return rows.map(_fromRow).toList();
  }

  Future<int> countPending() async {
    final db = await _open();
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM $_table WHERE isDirty = 1',
    );
    return rows.single['total']! as int;
  }

  Future<void> insertAll(List<Task> tasks) async {
    final db = await _open();
    await db.transaction((txn) async {
      for (final task in tasks) {
        await _put(txn, task, isDirty: true);
      }
    });
  }

  /// Insere só as tarefas cujo id ainda não existe.
  Future<void> insertMissing(List<Task> tasks) async {
    final db = await _open();
    await db.transaction((txn) async {
      for (final task in tasks) {
        await txn.insert(
          _table,
          _toRow(task, isDirty: true),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    });
  }

  /// Grava uma edição feita agora.
  ///
  /// A data de edição nunca fica atrás da versão que este aparelho já tinha,
  /// mesmo com o relógio atrasado. Sem isso, editar uma tarefa que veio de um
  /// aparelho adiantado perderia o conflito para a versão antiga.
  Future<void> saveEdit(Task task, {required DateTime now}) async {
    final db = await _open();
    await db.transaction((txn) async {
      final rows = await txn.query(
        _table,
        columns: ['updatedAt'],
        where: 'id = ?',
        whereArgs: [task.id],
      );
      // O banco guarda milissegundos; comparar com mais precisão deixaria duas
      // edições seguidas com a mesma data.
      var updatedAt = DateTime.fromMillisecondsSinceEpoch(
        now.millisecondsSinceEpoch,
      );
      if (rows.isNotEmpty) {
        final previous = _toDate(rows.single['updatedAt']);
        if (!updatedAt.isAfter(previous)) {
          updatedAt = previous.add(const Duration(milliseconds: 1));
        }
      }
      await _put(txn, task.copyWith(updatedAt: updatedAt), isDirty: true);
    });
  }

  Future<void> remove(String id) async {
    final db = await _open();
    await db.delete(_table, where: 'id = ?', whereArgs: [id]);
  }

  /// Lê tudo, calcula o plano e grava o resultado em uma única transação, para
  /// não atropelar uma edição feita durante a sincronização.
  Future<void> merge(MergePlan Function(List<Task> local) plan) async {
    final db = await _open();
    await db.transaction((txn) async {
      final local = (await txn.query(_table)).map(_fromRow).toList();
      final result = plan(local);
      for (final task in result.synced) {
        await _put(txn, task, isDirty: false);
      }
      for (final task in result.pending) {
        await _put(txn, task, isDirty: true);
      }
    });
  }

  /// Marca como enviadas, exceto as que o usuário editou durante o envio.
  Future<void> markSynced(Iterable<Task> tasks) async {
    final db = await _open();
    await db.transaction((txn) async {
      for (final task in tasks) {
        await txn.update(
          _table,
          {'isDirty': 0},
          where: 'id = ? AND updatedAt = ?',
          whereArgs: [task.id, task.updatedAt.millisecondsSinceEpoch],
        );
      }
    });
  }

  Future<void> clear() async {
    final db = await _open();
    await db.delete(_table);
  }

  Future<void> close() async {
    final db = await _database;
    _database = null;
    await db?.close();
  }

  static Future<void> _put(
    DatabaseExecutor db,
    Task task, {
    required bool isDirty,
  }) {
    return db.insert(
      _table,
      _toRow(task, isDirty: isDirty),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Map<String, Object?> _toRow(Task task, {required bool isDirty}) {
    final dueDate = task.dueDate;
    return {
      'id': task.id,
      'title': task.title,
      'description': task.description,
      'priority': task.priority.name,
      'isCompleted': task.isCompleted ? 1 : 0,
      'isDeleted': task.isDeleted ? 1 : 0,
      'dueDate': dueDate == null ? null : formatIsoDate(dueDate),
      'createdAt': task.createdAt.millisecondsSinceEpoch,
      'updatedAt': task.updatedAt.millisecondsSinceEpoch,
      'isDirty': isDirty ? 1 : 0,
    };
  }

  static Task _fromRow(Map<String, Object?> row) {
    return Task(
      id: row['id']! as String,
      title: row['title']! as String,
      description: row['description']! as String,
      priority: TaskPriority.parse(row['priority']),
      isCompleted: row['isCompleted'] == 1,
      isDeleted: row['isDeleted'] == 1,
      dueDate: switch (row['dueDate']) {
        final String text => parseIsoDate(text),
        _ => null,
      },
      createdAt: _toDate(row['createdAt']),
      updatedAt: _toDate(row['updatedAt']),
    );
  }

  static DateTime _toDate(Object? millis) =>
      DateTime.fromMillisecondsSinceEpoch(millis! as int);
}
