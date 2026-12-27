/// Datas de calendário (sem hora), usadas no vencimento das tarefas.
///
/// O vencimento é um dia, não um instante: gravar meia-noite como timestamp
/// faria "15/01" virar "14/01" ao trocar de fuso. Por isso a data trafega como
/// texto `AAAA-MM-DD` e só existe em memória como um [DateTime] local à
/// meia-noite.
library;

final RegExp _isoDate = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

/// Descarta a hora de [value].
DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

/// Soma dias de calendário, sem sofrer com horário de verão.
DateTime addDays(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

/// Cria a data somente se ela existir: 31/02 devolve `null` em vez de 03/03.
DateTime? tryDate(int year, int month, int day) {
  final date = DateTime(year, month, day);
  final exists = date.year == year && date.month == month && date.day == day;
  return exists ? date : null;
}

String formatIsoDate(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

/// Lê `AAAA-MM-DD`; qualquer outro formato ou data inexistente vira `null`.
DateTime? parseIsoDate(String text) {
  final match = _isoDate.firstMatch(text);
  if (match == null) return null;
  return tryDate(
    int.parse(match.group(1)!),
    int.parse(match.group(2)!),
    int.parse(match.group(3)!),
  );
}
