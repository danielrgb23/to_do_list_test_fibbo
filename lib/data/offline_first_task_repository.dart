import 'package:uuid/uuid.dart';

import '../domain/task.dart';
import '../domain/task_merge.dart';
import '../domain/task_repository.dart';
import 'local/task_local_store.dart';
import 'remote/task_remote_store.dart';

String _randomId() => const Uuid().v4();

/// Grava primeiro no SQLite e sincroniza com a nuvem quando houver uma.
class OfflineFirstTaskRepository implements TaskRepository {
  OfflineFirstTaskRepository(
    this._local, {
    this._remote,
    this._now = DateTime.now,
    this._newId = _randomId,
  });

  /// Uma rodada resolve o caso normal; as outras só acontecem se outro
  /// aparelho gravar entre a leitura e o envio.
  static const int _maxRounds = 3;

  final TaskLocalStore _local;
  final TaskRemoteStore? _remote;
  final DateTime Function() _now;
  final String Function() _newId;

  Future<SyncResult>? _running;

  @override
  bool get canSync => _remote != null;

  @override
  Future<List<Task>> loadTasks() => _local.readVisible();

  @override
  Future<void> createAll(List<TaskDraft> drafts) {
    final now = _now();
    return _local.insertAll([
      for (final (index, draft) in drafts.indexed)
        Task(
          id: _newId(),
          title: draft.title,
          description: draft.description,
          priority: draft.priority,
          dueDate: draft.dueDate,
          // Mantém a ordem em que as tarefas foram escritas.
          createdAt: now.add(Duration(milliseconds: index)),
          updatedAt: now,
        ),
    ]);
  }

  @override
  Future<void> update(Task task) => _local.saveEdit(task, now: _now());

  @override
  Future<void> delete(Task task) {
    if (!canSync) return _local.remove(task.id);
    return _local.saveEdit(task.copyWith(isDeleted: true), now: _now());
  }

  @override
  Future<void> adopt(List<Task> tasks) {
    final now = _now();
    return _local.insertMissing([
      for (final task in tasks)
        task.hasKnownUpdate ? task : task.copyWith(updatedAt: now),
    ]);
  }

  @override
  Future<int> countPending() async => canSync ? _local.countPending() : 0;

  @override
  Future<void> clear() => _local.clear();

  /// Chamadas simultâneas compartilham a mesma execução.
  @override
  Future<SyncResult> sync() {
    final remote = _remote;
    if (remote == null) return Future.value(const SyncResult());
    return _running ??= _sync(remote).whenComplete(() => _running = null);
  }

  Future<SyncResult> _sync(TaskRemoteStore remote) async {
    for (var round = 0; round < _maxRounds; round++) {
      final cloud = await remote.fetchAll();
      await _local.merge(
        (local) => planMerge(
          local: local
              .where((task) => !cloud.unreadableIds.contains(task.id))
              .toList(),
          remote: cloud.tasks,
          now: _now(),
          newId: _newId,
        ),
      );

      final pending = (await _local.readPending())
          .where((task) => !cloud.unreadableIds.contains(task.id))
          .toList();
      var sent = 0;
      for (
        var start = 0;
        start < pending.length;
        start += remote.maxBatchSize
      ) {
        final end = start + remote.maxBatchSize;
        final chunk = pending.sublist(
          start,
          end < pending.length ? end : pending.length,
        );
        final accepted = await remote.push(chunk);
        await _local.markSynced(accepted);
        sent += accepted.length;
      }
      if (sent == pending.length) {
        return SyncResult(unreadableDocuments: cloud.unreadableIds.length);
      }
    }
    throw const SyncException(SyncFailure.unknown, 'a nuvem mudou sem parar');
  }
}
