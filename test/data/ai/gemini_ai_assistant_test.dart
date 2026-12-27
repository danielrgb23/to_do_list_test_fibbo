import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:to_do_list/data/ai/gemini_ai_assistant.dart';
import 'package:to_do_list/domain/ai_assistant.dart';
import 'package:to_do_list/domain/task.dart';

import '../../support/fakes.dart';

void main() {
  Future<List<TaskDraft>> captureFrom(String? response) =>
      GeminiAiAssistant((_) async => response)
          .captureTasks('texto', today: wednesday);

  Matcher failsWith(AiFailure failure) =>
      throwsA(isA<AiException>().having((e) => e.failure, 'failure', failure));

  test('converte uma resposta válida', () async {
    final drafts = await captureFrom('''
      {"tasks": [
        {"title": " Pagar a luz ", "description": null,
         "priority": "high", "dueDate": "2026-12-31"},
        {"title": "Comprar pão", "priority": "medium", "dueDate": null}
      ]}
    ''');

    expect(drafts, hasLength(2));
    expect(drafts.first.title, 'Pagar a luz');
    expect(drafts.first.priority, TaskPriority.high);
    expect(drafts.first.dueDate, DateTime(2026, 12, 31));
    expect(drafts.last.dueDate, isNull);
  });

  test('lista vazia é uma resposta válida', () async {
    expect(await captureFrom('{"tasks": []}'), isEmpty);
  });

  const valid = '"priority": "low", "dueDate": null';
  for (final (name, response) in [
    ('vazia', ''),
    ('ausente', null),
    ('que não é JSON', 'Claro! Aqui estão as suas tarefas:'),
    ('cortada no meio', '{"tasks": [{"title": "Pagar'),
    ('com a raiz errada', '[]'),
    ('sem a lista', '{"itens": []}'),
    ('com item que não é objeto', '{"tasks": ["Pagar a luz"]}'),
    ('sem título', '{"tasks": [{$valid}]}'),
    ('com título em branco', '{"tasks": [{"title": "  ", $valid}]}'),
    ('com título numérico', '{"tasks": [{"title": 1, $valid}]}'),
    (
      'com prioridade desconhecida',
      '{"tasks": [{"title": "A", "priority": "altíssima", "dueDate": null}]}',
    ),
    (
      'com data que não existe',
      '{"tasks": [{"title": "A", "priority": "low", "dueDate": "2027-02-31"}]}',
    ),
    (
      'com um item ruim entre itens bons',
      '{"tasks": [{"title": "A", $valid}, {"title": "", $valid}]}',
    ),
  ]) {
    test('descarta resposta $name', () {
      expect(captureFrom(response), failsWith(AiFailure.invalidResponse));
    });
  }

  test('repassa a falha de rede', () {
    final assistant = GeminiAiAssistant(
      (_) async => throw const AiException(AiFailure.network),
    );

    expect(
      assistant.captureTasks('texto', today: wednesday),
      failsWith(AiFailure.network),
    );
  });

  test('desiste quando o modelo demora demais', () {
    final assistant = GeminiAiAssistant(
      (_) => Completer<String?>().future,
      timeout: const Duration(milliseconds: 10),
    );

    expect(
      assistant.captureTasks('texto', today: wednesday),
      failsWith(AiFailure.network),
    );
  });

  test('envia a data de hoje e delimita o texto do usuário', () async {
    late String prompt;
    await GeminiAiAssistant((value) async {
      prompt = value;
      return '{"tasks": []}';
    }).captureTasks('pagar a luz', today: wednesday);

    expect(prompt, contains('quarta-feira, 2026-12-30'));
    expect(prompt, contains('<texto>\npagar a luz\n</texto>'));
  });

  test('sem configuração, falha com clareza', () {
    expect(
      const UnconfiguredAiAssistant().captureTasks('x', today: wednesday),
      failsWith(AiFailure.notConfigured),
    );
  });
}
