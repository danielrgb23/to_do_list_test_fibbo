import 'task.dart';

enum MergeOutcome { identical, keepLocal, takeRemote, keepBoth }

/// Política de conflito entre a cópia local e a da nuvem da mesma tarefa.
///
/// 1. As duas têm data de edição: vence a mais recente, inclusive quando a
///    edição mais recente é uma exclusão. Empate fica com a nuvem, para que
///    todos os aparelhos cheguem ao mesmo resultado.
/// 2. Alguma veio de versão antiga, sem data de edição: o id numérico era
///    gerado por aparelho, então ids iguais podem ser tarefas diferentes.
///    Com títulos diferentes, ficam as duas.
///
/// O motivo de cada regra está em docs/adr/0002-politica-de-conflito.md.
MergeOutcome resolveConflict({required Task local, required Task remote}) {
  if (local.hasKnownUpdate && remote.hasKnownUpdate) {
    if (local.updatedAt.isAfter(remote.updatedAt)) {
      return MergeOutcome.keepLocal;
    }
    if (remote.updatedAt.isAfter(local.updatedAt)) {
      return MergeOutcome.takeRemote;
    }
    return local.hasSameContentAs(remote)
        ? MergeOutcome.identical
        : MergeOutcome.takeRemote;
  }

  if (local.title != remote.title) {
    // Uma exclusão local só vale para a tarefa que o usuário viu.
    return local.isDeleted ? MergeOutcome.takeRemote : MergeOutcome.keepBoth;
  }
  return remote.hasKnownUpdate
      ? MergeOutcome.takeRemote
      : MergeOutcome.keepLocal;
}

/// O que gravar no banco local depois de comparar com a nuvem.
class MergePlan {
  const MergePlan({required this.synced, required this.pending});

  /// Já iguais à nuvem.
  final List<Task> synced;

  /// Precisam ser enviadas.
  final List<Task> pending;
}

/// Compara as duas cópias e diz o que muda, sem tocar em banco nem rede.
MergePlan planMerge({
  required List<Task> local,
  required List<Task> remote,
  required DateTime now,
  required String Function() newId,
}) {
  final synced = <Task>[];
  final pending = <Task>[];
  final remoteById = {for (final task in remote) task.id: task};

  // Registro antigo ganha data de edição na primeira sincronização. Assim a
  // regra de "ficam as duas" não volta a valer quando a tarefa for renomeada.
  Task stamped(Task task) {
    final updatedAt = task.hasKnownUpdate ? task.updatedAt : now;
    return task.isDeleted
        ? task.asTombstone(updatedAt: updatedAt)
        : task.copyWith(updatedAt: updatedAt);
  }

  void acceptRemote(Task task) {
    (task.hasKnownUpdate ? synced : pending).add(stamped(task));
  }

  for (final mine in local) {
    final theirs = remoteById.remove(mine.id);
    if (theirs == null) {
      pending.add(stamped(mine));
      continue;
    }
    switch (resolveConflict(local: mine, remote: theirs)) {
      case MergeOutcome.identical:
        synced.add(mine);
      case MergeOutcome.keepLocal:
        pending.add(stamped(mine));
      case MergeOutcome.takeRemote:
        acceptRemote(theirs);
      case MergeOutcome.keepBoth:
        acceptRemote(theirs);
        pending.add(mine.copyWith(id: newId(), updatedAt: now));
    }
  }

  // Só existem na nuvem. Exclusões de tarefas que este aparelho nunca teve
  // não interessam aqui.
  remoteById.values.where((task) => !task.isDeleted).forEach(acceptRemote);

  return MergePlan(synced: synced, pending: pending);
}
