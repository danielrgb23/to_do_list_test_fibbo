import 'package:material_ui/material_ui.dart';

import '../../domain/calendar_date.dart';

/// "Hoje", "Amanhã" ou a data por extenso.
String describeDueDate(BuildContext context, DateTime date) {
  final today = dateOnly(DateTime.now());
  if (date == today) return 'Hoje';
  if (date == addDays(today, 1)) return 'Amanhã';
  return MaterialLocalizations.of(context).formatMediumDate(date);
}

/// Botão para escolher ou limpar o vencimento.
class DueDateField extends StatelessWidget {
  const DueDateField({super.key, required this.value, required this.onChanged});

  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    return Row(
      children: [
        Flexible(
          child: OutlinedButton.icon(
            onPressed: () => _pick(context),
            icon: const Icon(Icons.event_outlined),
            label: Text(
              value == null
                  ? 'Definir vencimento'
                  : 'Vence: ${describeDueDate(context, value)}',
            ),
          ),
        ),
        if (value != null)
          IconButton(
            onPressed: () => onChanged(null),
            tooltip: 'Remover vencimento',
            icon: const Icon(Icons.close),
          ),
      ],
    );
  }

  Future<void> _pick(BuildContext context) async {
    final today = dateOnly(DateTime.now());
    final current = value;
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? today,
      // Uma tarefa atrasada precisa poder ser reaberta com a data que tem.
      firstDate: current != null && current.isBefore(today) ? current : today,
      lastDate: _latest(current, DateTime(today.year + 10, 12, 31)),
    );
    if (picked != null) onChanged(dateOnly(picked));
  }

  static DateTime _latest(DateTime? a, DateTime b) =>
      a != null && a.isAfter(b) ? a : b;
}
