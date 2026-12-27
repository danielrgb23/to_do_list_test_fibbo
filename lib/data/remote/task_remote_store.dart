import '../../domain/task.dart';

/// Cópia das tarefas de uma conta na nuvem.
abstract interface class TaskRemoteStore {
  /// Quantas tarefas cabem em um envio atômico.
  int get maxBatchSize;

  Future<RemoteTasks> fetchAll();

  /// Envia todas ou nenhuma e devolve as aceitas. Fica de fora a tarefa que
  /// outro aparelho atualizou depois da leitura.
  Future<List<Task>> push(List<Task> tasks);
}

class RemoteTasks {
  const RemoteTasks(this.tasks, {this.unreadableIds = const {}});

  final List<Task> tasks;

  /// Documentos que não puderam ser interpretados.
  final Set<String> unreadableIds;
}
