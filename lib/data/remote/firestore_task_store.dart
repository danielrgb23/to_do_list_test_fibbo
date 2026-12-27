import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/task.dart';
import '../../domain/task_repository.dart';
import 'task_document.dart';
import 'task_remote_store.dart';

class FirestoreTaskStore implements TaskRemoteStore {
  FirestoreTaskStore(this._firestore, {required String uid})
    : _tasks = _firestore.collection('users').doc(uid).collection('tasks');

  static const Duration _timeout = Duration(seconds: 20);

  final FirebaseFirestore _firestore;
  final CollectionReference<Map<String, dynamic>> _tasks;

  @override
  int get maxBatchSize => 100;

  @override
  Future<RemoteTasks> fetchAll() {
    return _guard(() async {
      // Sem `Source.server`, o Firestore responderia offline com o cache dele
      // e a sincronização pareceria ter dado certo.
      final snapshot = await _tasks
          .get(const GetOptions(source: Source.server))
          .timeout(_timeout);

      final tasks = <Task>[];
      final unreadableIds = <String>{};
      for (final document in snapshot.docs) {
        final task = TaskDocument.decode(document.id, document.data());
        if (task == null) {
          unreadableIds.add(document.id);
        } else {
          tasks.add(task);
        }
      }
      return RemoteTasks(tasks, unreadableIds: unreadableIds);
    });
  }

  /// Usa transação, e não `WriteBatch`, por dois motivos: sem conexão ela
  /// falha na hora, em vez de deixar a escrita em uma fila fora do nosso
  /// controle, e permite conferir a versão da nuvem no mesmo passo da escrita.
  @override
  Future<List<Task>> push(List<Task> tasks) {
    return _guard(() {
      return _firestore.runTransaction((transaction) async {
        // O bloco pode rodar mais de uma vez; a lista precisa nascer aqui.
        final accepted = <Task>[];
        for (final task in tasks) {
          final current = await transaction.get(_tasks.doc(task.id));
          final data = current.data();
          if (data == null ||
              !TaskDocument.readUpdatedAt(data).isAfter(task.updatedAt)) {
            accepted.add(task);
          }
        }
        for (final task in accepted) {
          transaction.set(_tasks.doc(task.id), TaskDocument.encode(task));
        }
        return accepted;
      }, timeout: _timeout);
    });
  }

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on TimeoutException catch (error) {
      throw SyncException(SyncFailure.offline, error);
    } on FirebaseException catch (error) {
      final failure = switch (error.code) {
        'unavailable' || 'deadline-exceeded' => SyncFailure.offline,
        'permission-denied' ||
        'unauthenticated' => SyncFailure.permissionDenied,
        _ => SyncFailure.unknown,
      };
      throw SyncException(failure, error);
    }
  }
}
