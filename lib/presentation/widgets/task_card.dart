import 'package:material_ui/material_ui.dart';

import '../../domain/task.dart';
import 'due_date.dart';
import 'priority_field.dart';

class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.task,
    required this.onToggle,
    required this.onOpen,
    required this.onDelete,
  });

  final Task task;
  final ValueChanged<bool> onToggle;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dueDate = task.dueDate;
    final isOverdue = task.isOverdue(DateTime.now());
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
      child: ListTile(
        onTap: onOpen,
        leading: Checkbox(
          value: task.isCompleted,
          semanticLabel: 'Concluir ${task.title}',
          onChanged: (value) => onToggle(value ?? false),
        ),
        title: Text(
          task.title,
          style: task.isCompleted
              ? const TextStyle(decoration: TextDecoration.lineThrough)
              : null,
        ),
        subtitle: Wrap(
          spacing: 12,
          children: [
            Text(
              'Prioridade ${task.priority.label.toLowerCase()}',
              style: TextStyle(color: priorityColor(context, task.priority)),
            ),
            if (dueDate != null)
              Text(
                '${isOverdue ? 'Atrasada' : 'Vence'}: '
                '${describeDueDate(context, dueDate)}',
                style: isOverdue ? TextStyle(color: colors.error) : null,
              ),
          ],
        ),
        trailing: IconButton(
          onPressed: onDelete,
          tooltip: 'Excluir tarefa',
          icon: const Icon(Icons.delete_outline),
        ),
      ),
    );
  }
}
