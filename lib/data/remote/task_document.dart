import '../../domain/calendar_date.dart';
import '../../domain/task.dart';

/// Converte a tarefa para o documento `users/{uid}/tasks/{id}` e de volta.
abstract final class TaskDocument {
  static Map<String, Object?> encode(Task task) {
    final control = {
      'schemaVersion': 2,
      'isDeleted': task.isDeleted,
      'createdAt': task.createdAt.millisecondsSinceEpoch,
      'updatedAt': task.updatedAt.millisecondsSinceEpoch,
    };
    // A marca de exclusão vai sem o texto da tarefa.
    if (task.isDeleted) return control;

    final dueDate = task.dueDate;
    return {
      ...control,
      'title': task.title,
      'description': task.description,
      'priority': task.priority.name,
      'isCompleted': task.isCompleted,
      'dueDate': dueDate == null ? null : formatIsoDate(dueDate),
    };
  }

  /// Lê o formato atual e o das versões antigas, que gravavam 0/1 e `isView`.
  /// Devolve `null` se o documento não for uma tarefa.
  static Task? decode(String id, Map<String, Object?> data) {
    final isDeleted = data['isDeleted'] == true || data['isView'] == 0;
    final title = data['title'];
    if (!isDeleted && (title is! String || title.trim().isEmpty)) return null;

    final updatedAt = readUpdatedAt(data);
    return Task(
      id: id,
      title: title is String ? title : '',
      description: switch (data['description']) {
        final String text => text,
        _ => '',
      },
      priority: TaskPriority.parse(data['priority']),
      isCompleted: data['isCompleted'] == true || data['isCompleted'] == 1,
      isDeleted: isDeleted,
      dueDate: switch (data['dueDate']) {
        final String text => parseIsoDate(text),
        _ => null,
      },
      createdAt: switch (data['createdAt']) {
        final int millis => DateTime.fromMillisecondsSinceEpoch(millis),
        _ => updatedAt,
      },
      updatedAt: updatedAt,
    );
  }

  static DateTime readUpdatedAt(Map<String, Object?> data) {
    return switch (data['updatedAt']) {
      final int millis => DateTime.fromMillisecondsSinceEpoch(millis),
      _ => Task.unknownUpdate,
    };
  }
}
