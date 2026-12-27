import 'dart:convert';

import '../../domain/ai_assistant.dart';
import '../../domain/calendar_date.dart';
import '../../domain/task.dart';

/// Contrato da captura inteligente, usado pelos dois modos.
///
/// O esquema é enviado ao modelo, mas a resposta é conferida aqui de novo:
/// esquema no pedido reduz erros, não garante a saída.
abstract final class CaptureSchema {
  static const int maxTasks = 20;
  static const int maxTitleLength = 120;
  static const int maxDescriptionLength = 1100;

  static final Map<String, Object?> json = {
    'type': 'object',
    'required': ['tasks'],
    'properties': {
      'tasks': {
        'type': 'array',
        'maxItems': maxTasks,
        'items': {
          'type': 'object',
          'required': ['title', 'priority', 'dueDate'],
          'properties': {
            'title': {
              'type': 'string',
              'description': 'Ação curta, sem data nem prioridade.',
            },
            'description': {
              'type': ['string', 'null'],
              'description': 'Detalhes citados no texto, se houver.',
            },
            'priority': {
              'type': 'string',
              'enum': [
                for (final priority in TaskPriority.values) priority.name,
              ],
            },
            'dueDate': {
              'type': ['string', 'null'],
              'description': 'Vencimento em AAAA-MM-DD, ou null.',
            },
          },
        },
      },
    },
  };

  /// Valida a resposta em texto. Qualquer desvio descarta a resposta inteira:
  /// mostrar só a parte válida esconderia do usuário que algo se perdeu.
  static List<TaskDraft> decode(String? text) {
    if (text == null || text.trim().isEmpty) _reject('resposta vazia');
    try {
      return validate(jsonDecode(text));
    } on FormatException catch (error) {
      _reject('JSON inválido: ${error.message}');
    }
  }

  static List<TaskDraft> validate(Object? root) {
    if (root is! Map<String, Object?>) _reject('a raiz não é um objeto');
    final tasks = root['tasks'];
    if (tasks is! List<Object?>) _reject('"tasks" não é uma lista');
    if (tasks.length > maxTasks) {
      throw const AiException(AiFailure.tooManyTasks);
    }
    return [for (final task in tasks) _validateTask(task)];
  }

  static TaskDraft _validateTask(Object? item) {
    if (item is! Map<String, Object?>) _reject('tarefa não é um objeto');

    final title = item['title'];
    if (title is! String || title.trim().isEmpty) _reject('tarefa sem título');
    if (title.trim().length > maxTitleLength) _reject('título longo demais');

    final description = item['description'];
    if (description is! String?) _reject('descrição não é texto');
    if ((description?.length ?? 0) > maxDescriptionLength) {
      _reject('descrição longa demais');
    }

    final priority = TaskPriority.values.asNameMap()[item['priority']];
    if (priority == null) _reject('prioridade desconhecida');

    final dueDateText = item['dueDate'];
    if (dueDateText is! String?) _reject('data não é texto');
    final dueDate = dueDateText == null ? null : parseIsoDate(dueDateText);
    if (dueDateText != null && dueDate == null) _reject('data inexistente');

    return TaskDraft(
      title: title.trim(),
      description: description?.trim() ?? '',
      priority: priority,
      dueDate: dueDate,
    );
  }

  static Never _reject(String reason) =>
      throw AiException(AiFailure.invalidResponse, reason);
}
