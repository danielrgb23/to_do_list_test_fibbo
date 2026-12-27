import '../../domain/calendar_date.dart';

/// Procura a primeira expressão de data de [text] e a retira do texto.
///
/// Datas sem ano, dias do mês e dias da semana apontam para a próxima
/// ocorrência. Uma data que não existe (31/02) não é reconhecida e continua no
/// texto.
({DateTime? date, String rest}) extractDate(String text, DateTime today) {
  final base = dateOnly(today);
  for (final (pattern, resolve) in _rules) {
    for (final match in pattern.allMatches(text)) {
      final date = resolve(match, base);
      if (date == null) continue;
      final rest = text.replaceRange(match.start, match.end, ' ');
      return (date: date, rest: rest);
    }
  }
  return (date: null, rest: text);
}

typedef _Resolver = DateTime? Function(RegExpMatch match, DateTime today);

/// `\b` só conhece letras sem acento: em "amanhã" ele falharia no final.
RegExp _rule(String pattern) => RegExp(
  '(?<![\\p{L}\\d/])$_before(?:$pattern)(?![\\p{L}\\d/])',
  caseSensitive: false,
  unicode: true,
);

/// Preposição que some junto com a data.
const String _before =
    r'(?:(?:até|para|pra|em|no|na|nesta|neste|nessa|nesse|esta|este|essa|esse)'
    r' (?:o |a )?)?';

const List<String> _months = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];

const Map<String, int> _numbers = {
  'um': 1,
  'uma': 1,
  'dois': 2,
  'duas': 2,
  'três': 3,
  'tres': 3,
  'quatro': 4,
  'cinco': 5,
  'seis': 6,
  'sete': 7,
};

/// Da mais específica para a mais geral: "depois de amanhã" antes de "amanhã".
final List<(RegExp, _Resolver)> _rules = [
  (_rule('depois de amanh[ãa]'), (_, today) => addDays(today, 2)),
  (_rule('amanh[ãa]'), (_, today) => addDays(today, 1)),
  (_rule('hoje'), (_, today) => today),
  (
    _rule(
      r'(?:daqui a |dentro de )?(\d{1,3}|'
      '${_numbers.keys.join('|')}'
      r') (dia|semana)s?',
    ),
    (match, today) {
      // "por 3 dias" é duração, não prazo.
      if (!_deadline.hasMatch(match[0]!)) return null;
      final amount =
          _numbers[match[1]!.toLowerCase()] ?? int.parse(match[1]!);
      final isWeek = match[2]!.toLowerCase() == 'semana';
      return addDays(today, isWeek ? amount * 7 : amount);
    },
  ),
  (
    _rule('(?:a )?(?:semana que vem|próxima semana)'),
    // Segunda-feira da semana seguinte.
    (_, today) => addDays(today, 8 - today.weekday),
  ),
  (
    _rule(r'(?:dia )?(\d{1,2})/(\d{1,2})(?:/(\d{4}|\d{2}))?'),
    (match, today) =>
        _resolveDayMonth(match[1]!, int.parse(match[2]!), match[3], today),
  ),
  (
    _rule(
      r'(?:dia )?(\d{1,2})º? de '
      '(${_months.join('|')}|marco)'
      r'(?: de (\d{4}))?',
    ),
    (match, today) {
      final name = match[2]!.toLowerCase().replaceFirst('marco', 'março');
      final month = _months.indexOf(name) + 1;
      return _resolveDayMonth(match[1]!, month, match[3], today);
    },
  ),
  (
    _rule(r'dia (\d{1,2})'),
    (match, today) {
      final day = int.parse(match[1]!);
      if (day < 1 || day > 31) return null;
      // Pula meses que não têm o dia: "dia 31" em abril é 31 de maio.
      for (var month = today.month; ; month++) {
        final date = DateTime(today.year, month, day);
        if (date.day == day && !date.isBefore(today)) return date;
      }
    },
  ),
  (_weekday, _resolveWeekday),
];

final RegExp _deadline = RegExp(
  '^(?:em|daqui a|dentro de|para daqui a|pra daqui a) ',
  caseSensitive: false,
);

const Map<String, int> _weekdays = {
  'segunda': DateTime.monday,
  'terça': DateTime.tuesday,
  'terca': DateTime.tuesday,
  'quarta': DateTime.wednesday,
  'quinta': DateTime.thursday,
  'sexta': DateTime.friday,
  'sábado': DateTime.saturday,
  'sabado': DateTime.saturday,
  'domingo': DateTime.sunday,
};

/// "segunda", "terça" etc. também são ordinais ("segunda via do boleto"). Sem
/// "-feira" nem preposição, só valem no fim do trecho ou antes de um verbo.
/// "toda segunda" fica de fora porque o app não tem tarefa recorrente.
final RegExp _weekday = RegExp(
  r'(?<![\p{L}\d])(?<!toda |todo |cada )'
  r'(?:'
  r'(?:até|para|pra|na|no|nesta|neste|nessa|nesse|esta|este) (?:a |o )?'
  r'(?:próxim[ao] )?'
  '(${_weekdays.keys.join('|')})(?:[- ]feira)?'
  r'|(?:a |o )?próxim[ao] '
  '(${_weekdays.keys.join('|')})(?:[- ]feira)?'
  '|(${_weekdays.keys.join('|')})(?:[- ]feira)'
  '|(${_weekdays.keys.join('|')})'
  r'(?=\s*$|[:,]|\s+que vem|\s+\p{L}+[aei]r(?!\p{L}))'
  r')(?:\s+que vem)?(?![\p{L}\d])',
  caseSensitive: false,
  unicode: true,
);

DateTime _resolveWeekday(RegExpMatch match, DateTime today) {
  final name = (match[1] ?? match[2] ?? match[3] ?? match[4])!.toLowerCase();
  final ahead = (_weekdays[name]! - today.weekday) % 7;
  // Citar o dia da semana de hoje aponta para a semana que vem; para hoje
  // existe a palavra "hoje".
  return addDays(today, ahead == 0 ? 7 : ahead);
}

DateTime? _resolveDayMonth(
  String day,
  int month,
  String? year,
  DateTime today,
) {
  final dayNumber = int.parse(day);
  if (year != null) {
    final yearNumber = int.parse(year);
    return tryDate(
      yearNumber < 100 ? 2000 + yearNumber : yearNumber,
      month,
      dayNumber,
    );
  }
  final thisYear = tryDate(today.year, month, dayNumber);
  if (thisYear != null && !thisYear.isBefore(today)) return thisYear;
  return tryDate(today.year + 1, month, dayNumber);
}
