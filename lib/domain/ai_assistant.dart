import 'task.dart';

enum AiMode {
  /// Regras locais, sem rede e sem modelo.
  demo,

  /// Gemini, pelo Firebase AI Logic.
  gemini,
}

/// Transforma texto livre em rascunhos de tarefa.
///
/// O assistente só sugere: quem grava é o usuário, ao confirmar a revisão.
abstract interface class AiAssistant {
  AiMode get mode;

  /// [today] resolve datas relativas, como "amanhã".
  ///
  /// Lança [AiException] em caso de falha. Uma lista vazia significa que
  /// nenhuma tarefa foi encontrada no texto.
  Future<List<TaskDraft>> captureTasks(String text, {required DateTime today});
}

enum AiFailure {
  notConfigured(
    'O modo Gemini não está configurado neste build. '
    'Veja a seção sobre IA no README.',
  ),
  network('Não foi possível falar com o Gemini. Verifique a conexão.'),
  quotaExceeded('O limite de uso do Gemini foi atingido. Tente mais tarde.'),
  unavailable('O Gemini recusou o pedido ou está fora do ar. Tente de novo.'),
  tooManyTasks('Há tarefas demais em um texto só. Divida em partes menores.'),
  invalidResponse(
    'A resposta veio fora do formato esperado e foi descartada. '
    'Tente de novo ou reescreva o texto.',
  );

  const AiFailure(this.message);

  final String message;
}

class AiException implements Exception {
  const AiException(this.failure, [this.cause]);

  final AiFailure failure;
  final Object? cause;

  @override
  String toString() => 'AiException($failure, $cause)';
}
