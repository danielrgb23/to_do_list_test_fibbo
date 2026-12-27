import 'package:material_ui/material_ui.dart';

import '../../domain/task.dart';

Color priorityColor(BuildContext context, TaskPriority priority) {
  final colors = Theme.of(context).colorScheme;
  return switch (priority) {
    TaskPriority.high => colors.error,
    TaskPriority.medium => colors.primary,
    TaskPriority.low => colors.onSurfaceVariant,
  };
}

class PriorityField extends StatelessWidget {
  const PriorityField({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final TaskPriority value;
  final ValueChanged<TaskPriority> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Prioridade',
      container: true,
      child: SegmentedButton<TaskPriority>(
        segments: [
          for (final priority in TaskPriority.values)
            ButtonSegment(value: priority, label: Text(priority.label)),
        ],
        selected: {value},
        showSelectedIcon: false,
        onSelectionChanged: (selection) => onChanged(selection.single),
      ),
    );
  }
}
