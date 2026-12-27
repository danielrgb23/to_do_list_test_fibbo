import '../../domain/ai_assistant.dart';
import '../../domain/calendar_date.dart';
import '../../domain/task.dart';
import 'capture_schema.dart';
import 'portuguese_dates.dart';

/// Modo demonstração: regras fixas em português, sem rede e sem modelo.
///
/// Reconhece um conjunto pequeno e documentado de expressões. O que não
/// reconhece continua no título, para o usuário corrigir na revisão.
class DemoAiAssistant implements AiAssistant {
  const DemoAiAssistant();

  @override
  AiMode get mode => AiMode.demo;

  @override
  Future<List<TaskDraft>> captureTasks(
    String text, {
    required DateTime today,
  }) async {
    final found = <_Fragment>[];
    // Data ou prioridade que veio antes de qualquer tarefa ("urgente: ...").
    _Fragment? orphan;

    for (final sentence in text.split(_sentenceBreak)) {
      var isFirstInSentence = true;
      for (final piece in sentence.split(_softBreak)) {
        final fragment = _Fragment.read(piece, today);
        if (fragment.isEmpty) continue;

        if (fragment.title.isEmpty) {
          if (found.isEmpty) {
            orphan = fragment.over(orphan);
          } else {
            found.last = fragment.over(found.last);
          }
          continue;
        }

        if (isFirstInSentence || fragment.isSeparateFrom(found.last)) {
          found.add(fragment.over(orphan));
          orphan = null;
        } else {
          // "comprar pão, leite e ovos" é uma tarefa só.
          found.last = found.last.continuedBy(fragment);
        }
        isFirstInSentence = false;
      }
    }

    return CaptureSchema.validate({
      'tasks': [for (final fragment in found) fragment.toJson()],
    });
  }
}

const String _start = r'(?<![\p{L}\d])';
const String _end = r'(?![\p{L}\d])';

RegExp _words(String pattern) =>
    RegExp('$_start(?:$pattern)$_end', caseSensitive: false, unicode: true);

/// Fim de frase. O ponto só conta se vier seguido de espaço, e não depois de
/// abreviação ("Dra. Ana") nem de item numerado ("1. Pagar a luz").
final RegExp _sentenceBreak = RegExp(
  r'\n+|;|'
  r'(?<!(?:^|[^\p{L}])(?:dr|dra|sr|sra|av|prof|profa))'
  r'(?<!(?:^|\n)\s*\d{1,2})'
  r'[.!?]+(?=\s|$)',
  caseSensitive: false,
  unicode: true,
);

/// Palavras terminadas em -ar, -er ou -ir que não são verbos.
const String _notVerbs =
    'açúcar|ar|bar|celular|colar|colher|dólar|escolar|familiar|hambúrguer|'
    'lar|líder|lugar|mar|militar|mulher|par|particular|popular|pôster|'
    'qualquer|talher';

const String _verb =
    '(?!(?:$_notVerbs)$_end)'
    r'\p{L}*(?:[aei]r|pôr)'
    '$_end';

/// Vírgula, exceto a decimal ("R\$ 10,50"), ou "e" antes de outra ação.
final RegExp _softBreak = RegExp(
  r'\s*(?:(?<!\d),|,(?!\d))\s*(?:e\s+)?|\s+e\s+'
  '(?=$_verb)',
  caseSensitive: false,
  unicode: true,
);

final RegExp _startsWithVerb = RegExp(
  '^$_verb',
  caseSensitive: false,
  unicode: true,
);

// Vem antes de [_high]: "não é urgente" contém "urgente".
final RegExp _low = _words(
  r'(?:não é|nada|sem|pouco) (?:urgente|urgência|importante)|sem pressa|'
  r'quando (?:der|puder|sobrar tempo)|se (?:der|sobrar) tempo|'
  r'(?:com )?(?:prioridade baixa|baixa prioridade)',
);
final RegExp _medium = _words(
  r'(?:com )?(?:prioridade (?:média|normal)|média prioridade)',
);
final RegExp _high = _words(
  r'(?:é |muito |super |com )*(?:urgente|urgência|urgentemente|importante)|'
  r'o quanto antes|o mais rápido possível|'
  r'(?:com )?(?:prioridade (?:alta|máxima)|alta prioridade)',
);

final RegExp _time = _words(
  r'(?:às|as|à|ao|a partir das|lá pelas) '
  r'(?:\d{1,2}(?:h(?:\d{2})?|:\d{2}h?)|meio-dia|meia-noite)',
);

/// Introduções que não fazem parte da ação.
final RegExp _leadIn = RegExp(
  r'^(?:e|também|depois|lembrete|lembrar(?:-me)? de|me lembr[ae] de|'
  r'não (?:posso )?esquecer(?: de)?|(?:eu )?(?:preciso|tenho que|tenho de)|'
  r'\d{1,2}[.)])(?=\s|$|[:,])[\s:,-]*|^[-–—•*:.\s]+',
  caseSensitive: false,
  unicode: true,
);

/// Preposições que sobram no fim quando a data é retirada ("entregar até").
final RegExp _danglingEnd = RegExp(
  r'(?:\s+(?:e|até|para|pra|em|no|na|de|do|da|é)|[\s,:;.–—-]+)$',
  caseSensitive: false,
  unicode: true,
);

class _Fragment {
  const _Fragment({
    required this.title,
    this.priority,
    this.dueDate,
    this.time,
  });

  factory _Fragment.read(String piece, DateTime today) {
    var text = piece;

    TaskPriority? priority;
    for (final (pattern, value) in [
      (_low, TaskPriority.low),
      (_medium, TaskPriority.medium),
      (_high, TaskPriority.high),
    ]) {
      if (!pattern.hasMatch(text)) continue;
      priority ??= value;
      text = text.replaceAll(pattern, ' ');
    }

    final time = _time.stringMatch(text);
    if (time != null) text = text.replaceFirst(time, ' ');

    final date = extractDate(text, today);

    return _Fragment(
      title: _tidy(date.rest),
      priority: priority,
      dueDate: date.date,
      time: time,
    );
  }

  final String title;
  final TaskPriority? priority;
  final DateTime? dueDate;
  final String? time;

  bool get hasDetails => priority != null || dueDate != null || time != null;
  bool get isEmpty => title.isEmpty && !hasDetails;
  bool get startsWithVerb => _startsWithVerb.hasMatch(title);

  /// "comprar pão, leite amanhã" continua a mesma compra; "dentista na sexta,
  /// reunião na segunda" são dois compromissos.
  bool isSeparateFrom(_Fragment previous) {
    if (startsWithVerb) return true;
    return hasDetails && (!previous.startsWithVerb || previous.dueDate != null);
  }

  /// Junta os dois, com preferência para os valores deste.
  _Fragment over(_Fragment? other) {
    if (other == null) return this;
    return _Fragment(
      title: title.isEmpty ? other.title : title,
      priority: priority ?? other.priority,
      dueDate: dueDate ?? other.dueDate,
      time: time ?? other.time,
    );
  }

  _Fragment continuedBy(_Fragment next) => _Fragment(
    title: '$title, ${next.title}',
    priority: priority ?? next.priority,
    dueDate: dueDate ?? next.dueDate,
    time: time ?? next.time,
  );

  Map<String, Object?> toJson() {
    const maxLength = CaptureSchema.maxTitleLength;
    final date = dueDate;
    final fits = title.length <= maxLength;
    final shortTitle = fits ? title : '${title.substring(0, maxLength - 1)}…';
    // O que não cabe na tarefa (hora, título comprido) vai para a descrição.
    final description = [
      if (time != null) 'Horário citado: $time',
      if (!fits) title,
    ].join('\n');
    return {
      'title': shortTitle[0].toUpperCase() + shortTitle.substring(1),
      'description': description,
      'priority': (priority ?? TaskPriority.medium).name,
      'dueDate': date == null ? null : formatIsoDate(date),
    };
  }

  static String _tidy(String text) {
    var tidy = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    var before = '';
    while (tidy != before) {
      before = tidy;
      tidy = tidy.replaceFirst(_leadIn, '').replaceFirst(_danglingEnd, '');
      tidy = tidy.trim();
    }
    return tidy;
  }
}
