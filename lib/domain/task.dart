import 'calendar_date.dart';

/// Prioridade da tarefa, da mais para a menos urgente.
///
/// A ordem de declaração é a ordem de exibição. Antes a prioridade era texto e
/// a ordenação era alfabética ("Alta", "Baixa", "Media").
enum TaskPriority {
  high('Alta'),
  medium('Média'),
  low('Baixa');

  const TaskPriority(this.label);

  final String label;

  /// Lê o código atual (`high`) e os textos gravados por versões antigas.
  ///
  /// Um valor desconhecido vira [medium]: perder a tarefa por causa da
  /// prioridade seria pior.
  static TaskPriority parse(Object? value) {
    return switch (value.toString().trim().toLowerCase()) {
      'high' || 'alta' => high,
      'low' || 'baixa' => low,
      _ => medium,
    };
  }
}

/// Dados que o usuário informa ao criar uma tarefa. Também é a saída da
/// captura inteligente, antes da confirmação.
class TaskDraft {
  const TaskDraft({
    required this.title,
    this.description = '',
    this.priority = TaskPriority.medium,
    this.dueDate,
  });

  final String title;
  final String description;
  final TaskPriority priority;
  final DateTime? dueDate;

  TaskDraft copyWith({
    String? title,
    TaskPriority? priority,
    DateTime? Function()? dueDate,
  }) {
    return TaskDraft(
      title: title ?? this.title,
      description: description,
      priority: priority ?? this.priority,
      dueDate: dueDate == null ? this.dueDate : dueDate(),
    );
  }
}

class Task {
  const Task({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.description = '',
    this.priority = TaskPriority.medium,
    this.isCompleted = false,
    this.isDeleted = false,
    this.dueDate,
  });

  /// Marca registros de versões antigas, que não guardavam a data de edição.
  static final DateTime unknownUpdate = DateTime.fromMillisecondsSinceEpoch(0);

  /// Identificador único entre aparelhos (UUID). Tarefas sincronizadas por
  /// versões antigas mantêm o id numérico, em texto.
  final String id;
  final String title;
  final String description;
  final TaskPriority priority;
  final bool isCompleted;

  /// Exclusão lógica: a marca precisa chegar à nuvem para que a tarefa também
  /// suma dos outros aparelhos.
  final bool isDeleted;

  /// Dia do vencimento, sem hora.
  final DateTime? dueDate;
  final DateTime createdAt;

  /// Última edição feita pelo usuário; é o que decide conflitos.
  final DateTime updatedAt;

  bool get hasKnownUpdate => updatedAt.isAfter(unknownUpdate);

  bool isOverdue(DateTime today) {
    final due = dueDate;
    return !isCompleted && due != null && due.isBefore(dateOnly(today));
  }

  Task copyWith({
    String? id,
    String? title,
    String? description,
    TaskPriority? priority,
    bool? isCompleted,
    bool? isDeleted,
    DateTime? Function()? dueDate,
    DateTime? updatedAt,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      priority: priority ?? this.priority,
      isCompleted: isCompleted ?? this.isCompleted,
      isDeleted: isDeleted ?? this.isDeleted,
      dueDate: dueDate == null ? this.dueDate : dueDate(),
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Versão excluída, sem o conteúdo: quem apaga uma tarefa não espera que o
  /// texto continue guardado.
  Task asTombstone({required DateTime updatedAt}) {
    return Task(
      id: id,
      title: '',
      isDeleted: true,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  /// Compara o que o usuário vê, ignorando id e datas de controle.
  bool hasSameContentAs(Task other) {
    return title == other.title &&
        description == other.description &&
        priority == other.priority &&
        isCompleted == other.isCompleted &&
        isDeleted == other.isDeleted &&
        dueDate == other.dueDate;
  }

  /// Ordem das listas: prioridade, vencimento (sem data por último) e criação.
  static int compare(Task a, Task b) {
    final byPriority = a.priority.index.compareTo(b.priority.index);
    if (byPriority != 0) return byPriority;

    final byDueDate = switch ((a.dueDate, b.dueDate)) {
      (null, null) => 0,
      (null, _) => 1,
      (_, null) => -1,
      (final dueA?, final dueB?) => dueA.compareTo(dueB),
    };
    if (byDueDate != 0) return byDueDate;

    return a.createdAt.compareTo(b.createdAt);
  }
}
