import 'package:flutter_test/flutter_test.dart';
import 'package:to_do_list/domain/calendar_date.dart';
import 'package:to_do_list/domain/task.dart';

import '../support/fakes.dart';

void main() {
  group('Task', () {
    final sample = Task(
      id: '1',
      title: 'Pagar a luz',
      description: 'Conta de dezembro',
      priority: TaskPriority.high,
      dueDate: DateTime(2026, 12, 31),
      createdAt: at(0),
      updatedAt: at(1),
    );

    test('Deve criar uma Task corretamente', () {
      expect(sample.id, '1');
      expect(sample.title, 'Pagar a luz');
      expect(sample.description, 'Conta de dezembro');
      expect(sample.priority, TaskPriority.high);
      expect(sample.isCompleted, isFalse);
      expect(sample.isDeleted, isFalse);
      expect(sample.dueDate, DateTime(2026, 12, 31));
    });

    test('Deve criar uma cópia de uma Task com alguns valores alterados', () {
      final updated = sample.copyWith(
        title: 'Pagar a água',
        isCompleted: true,
      );

      expect(updated.title, 'Pagar a água');
      expect(updated.isCompleted, isTrue);
      expect(updated.id, '1');
      expect(updated.description, 'Conta de dezembro');
      expect(updated.dueDate, sample.dueDate);
    });

    test('copyWith consegue remover o vencimento', () {
      expect(sample.copyWith(dueDate: () => null).dueDate, isNull);
    });

    test('a marca de exclusão não carrega o conteúdo', () {
      final tombstone = sample.asTombstone(updatedAt: at(5));

      expect(tombstone.id, '1');
      expect(tombstone.isDeleted, isTrue);
      expect(tombstone.title, isEmpty);
      expect(tombstone.description, isEmpty);
      expect(tombstone.dueDate, isNull);
    });

    test('só está atrasada depois do dia do vencimento', () {
      expect(sample.isOverdue(DateTime(2026, 12, 31, 23, 59)), isFalse);
      expect(sample.isOverdue(DateTime(2027)), isTrue);
      expect(
        sample.copyWith(isCompleted: true).isOverdue(DateTime(2027)),
        isFalse,
      );
    });
  });

  group('TaskPriority.parse', () {
    test('lê os textos gravados por versões antigas', () {
      expect(TaskPriority.parse('Alta'), TaskPriority.high);
      expect(TaskPriority.parse('Media'), TaskPriority.medium);
      expect(TaskPriority.parse('Média'), TaskPriority.medium);
      expect(TaskPriority.parse('Baixa'), TaskPriority.low);
    });

    test('lê o código atual de todas as prioridades', () {
      for (final priority in TaskPriority.values) {
        expect(TaskPriority.parse(priority.name), priority);
      }
    });

    test('usa a prioridade média para valor ausente ou desconhecido', () {
      expect(TaskPriority.parse(null), TaskPriority.medium);
      expect(TaskPriority.parse('Altíssima'), TaskPriority.medium);
    });
  });

  test('ordena por prioridade, vencimento e criação, não pelo alfabeto', () {
    final tasks = [
      task('baixa', priority: TaskPriority.low),
      task('média sem data', createdAt: at(1)),
      task('média mais nova', createdAt: at(2)),
      task('média depois', dueDate: DateTime(2027, 2)),
      task('média antes', dueDate: DateTime(2027)),
      task('alta', priority: TaskPriority.high),
    ]..sort(Task.compare);

    expect(tasks.map((task) => task.id), [
      'alta',
      'média antes',
      'média depois',
      'média sem data',
      'média mais nova',
      'baixa',
    ]);
  });

  group('datas de calendário', () {
    test('formata e lê o mesmo dia', () {
      final date = DateTime(2027, 1, 5);
      expect(formatIsoDate(date), '2027-01-05');
      expect(parseIsoDate('2027-01-05'), date);
    });

    test('recusa data inexistente ou em outro formato', () {
      expect(parseIsoDate('2027-02-31'), isNull);
      expect(parseIsoDate('2027-13-01'), isNull);
      expect(parseIsoDate('05/01/2027'), isNull);
      expect(parseIsoDate('2027-01-05T10:00:00'), isNull);
    });
  });
}
