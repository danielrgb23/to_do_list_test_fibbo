import 'package:flutter_test/flutter_test.dart';
import 'package:to_do_list/data/ai/demo_ai_assistant.dart';
import 'package:to_do_list/domain/ai_assistant.dart';
import 'package:to_do_list/domain/calendar_date.dart';
import 'package:to_do_list/domain/task.dart';

import '../../support/fakes.dart';

void main() {
  const assistant = DemoAiAssistant();

  /// Resume cada tarefa como "título | prioridade | data".
  Future<List<String>> capture(String text) async {
    final drafts = await assistant.captureTasks(text, today: wednesday);
    return [
      for (final TaskDraft(:title, :priority, :dueDate) in drafts)
        '$title | ${priority.name} | '
            '${dueDate == null ? '-' : formatIsoDate(dueDate)}',
    ];
  }

  test('separa ações e aplica data e prioridade à tarefa certa', () async {
    expect(await capture('amanhã pagar a luz, urgente, e comprar pão'), [
      'Pagar a luz | high | 2026-12-31',
      'Comprar pão | medium | -',
    ]);
  });

  test('não quebra uma lista de compras em várias tarefas', () async {
    expect(await capture('comprar pão, leite e ovos amanhã'), [
      'Comprar pão, leite e ovos | medium | 2026-12-31',
    ]);
  });

  test('aceita lista com marcadores e números', () async {
    expect(await capture('1. Pagar R\$ 10,50 da rifa\n- Lavar o carro'), [
      'Pagar R\$ 10,50 da rifa | medium | -',
      'Lavar o carro | medium | -',
    ]);
  });

  test('não confunde abreviação com fim de frase', () async {
    expect(await capture('Falar com a Dra. Ana até sexta. Correr'), [
      'Falar com a Dra. Ana | medium | 2027-01-01',
      'Correr | medium | -',
    ]);
  });

  for (final (text, date) in [
    ('entregar hoje', '2026-12-30'),
    ('entregar depois de amanhã', '2027-01-01'),
    ('entregar na sexta-feira', '2027-01-01'),
    ('entregar na próxima terça', '2027-01-05'),
    ('entregar na quarta', '2027-01-06'),
    ('entregar em 3 dias', '2027-01-02'),
    ('entregar daqui a duas semanas', '2027-01-13'),
    ('entregar semana que vem', '2027-01-04'),
    ('entregar dia 15', '2027-01-15'),
    ('entregar dia 31', '2026-12-31'),
    ('entregar 15/01', '2027-01-15'),
    ('entregar até 10 de março', '2027-03-10'),
    ('entregar 05/02/2028', '2028-02-05'),
  ]) {
    test('entende a data em "$text"', () async {
      expect(await capture(text), ['Entregar | medium | $date']);
    });
  }

  for (final text in [
    'Pagar a segunda via do boleto',
    'Viajar por 3 dias',
    'Entregar 31/02',
    'Toda segunda levar o lixo',
  ]) {
    test('não inventa data em "$text"', () async {
      expect(await capture(text), ['$text | medium | -']);
    });
  }

  for (final (text, priority) in [
    ('Urgente: organizar fotos', 'high'),
    ('organizar fotos, prioridade alta', 'high'),
    ('não é urgente: organizar fotos', 'low'),
    ('organizar fotos quando der', 'low'),
  ]) {
    test('entende a prioridade em "$text"', () async {
      expect(await capture(text), ['Organizar fotos | $priority | -']);
    });
  }

  test('guarda a hora citada na descrição', () async {
    final drafts = await assistant.captureTasks(
      'reunião amanhã às 14h',
      today: wednesday,
    );

    expect(drafts.single.title, 'Reunião');
    expect(drafts.single.description, 'Horário citado: às 14h');
  });

  test('texto sem tarefa devolve lista vazia', () async {
    expect(await capture('urgente'), isEmpty);
    expect(await capture(' , . \n'), isEmpty);
  });

  test('título longo é cortado e o texto completo fica na descrição', () async {
    final text = 'Escrever ${'muito ' * 30}texto';
    final draft = (await assistant.captureTasks(text, today: wednesday)).single;

    expect(draft.title.length, 120);
    expect(draft.title, endsWith('…'));
    expect(draft.description, contains('texto'));
  });

  test('avisa quando há tarefas demais', () {
    final text = List.generate(21, (index) => 'Tarefa $index').join('\n');

    expect(
      assistant.captureTasks(text, today: wednesday),
      throwsA(
        isA<AiException>().having(
          (e) => e.failure,
          'failure',
          AiFailure.tooManyTasks,
        ),
      ),
    );
  });
}
