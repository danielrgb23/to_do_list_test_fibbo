import 'task.dart';

/// Tarefas de uma conta ou do modo sem conta.
///
/// O banco local é a fonte da verdade: toda escrita termina nele e a nuvem é
/// atualizada depois, por [sync].
abstract interface class TaskRepository {
  /// `false` no modo sem conta, em que nada sai do aparelho.
  bool get canSync;

  Future<List<Task>> loadTasks();

  /// Grava todos os rascunhos ou nenhum.
  Future<void> createAll(List<TaskDraft> drafts);

  /// Grava a edição. Serve também para desfazer uma exclusão.
  Future<void> update(Task task);

  Future<void> delete(Task task);

  /// Recebe tarefas de outro repositório preservando os ids, para que repetir
  /// a operação não crie duplicatas.
  Future<void> adopt(List<Task> tasks);

  /// Alterações que ainda não chegaram à nuvem.
  Future<int> countPending();

  /// Junta local e nuvem. Lança [SyncException] se não conseguir concluir; o
  /// que faltou continua pendente.
  Future<SyncResult> sync();

  /// Apaga a cópia local.
  Future<void> clear();
}

class SyncResult {
  const SyncResult({this.unreadableDocuments = 0});

  /// Documentos da nuvem fora do formato esperado. São ignorados, não
  /// sobrescritos.
  final int unreadableDocuments;
}

enum SyncFailure { offline, permissionDenied, unknown }

class SyncException implements Exception {
  const SyncException(this.failure, [this.cause]);

  final SyncFailure failure;
  final Object? cause;

  @override
  String toString() => 'SyncException($failure, $cause)';
}
