import 'package:flutter_test/flutter_test.dart';
import 'package:to_do_list/data/remote/task_document.dart';
import 'package:to_do_list/domain/task.dart';

import '../support/fakes.dart';

void main() {
  test('Deve converter uma Task para um Map corretamente', () {
    final data = TaskDocument.encode(
      task(
        'a',
        title: 'Pagar a luz',
        priority: TaskPriority.high,
        dueDate: DateTime(2026, 12, 31),
        updatedAt: at(3),
      ),
    );

    expect(data, {
      'schemaVersion': 2,
      'title': 'Pagar a luz',
      'description': '',
      'priority': 'high',
      'isCompleted': false,
      'isDeleted': false,
      'dueDate': '2026-12-31',
      'createdAt': at(0).millisecondsSinceEpoch,
      'updatedAt': at(3).millisecondsSinceEpoch,
    });
  });

  test('Deve converter um Map para uma Task corretamente', () {
    final original = task(
      'a',
      priority: TaskPriority.low,
      isCompleted: true,
      dueDate: DateTime(2027),
      updatedAt: at(3),
    );
    final decoded = TaskDocument.decode('a', TaskDocument.encode(original))!;

    expect(decoded.id, 'a');
    expect(decoded.hasSameContentAs(original), isTrue);
    expect(decoded.createdAt, original.createdAt);
    expect(decoded.updatedAt, original.updatedAt);
  });

  test('a exclusão vai para a nuvem sem o texto da tarefa', () {
    final data = TaskDocument.encode(task('a', isDeleted: true));

    expect(data.containsKey('title'), isFalse);
    expect(TaskDocument.decode('a', data)!.isDeleted, isTrue);
  });

  test('lê o formato das versões antigas', () {
    final decoded = TaskDocument.decode('7', {
      'id': 7,
      'title': 'Antiga',
      'description': null,
      'priority': 'Alta',
      'isCompleted': 1,
      'isView': 1,
      'userId': 'ana',
    })!;

    expect(decoded.id, '7');
    expect(decoded.priority, TaskPriority.high);
    expect(decoded.isCompleted, isTrue);
    expect(decoded.isDeleted, isFalse);
    expect(decoded.hasKnownUpdate, isFalse);
  });

  test('recusa documento que não é uma tarefa', () {
    expect(TaskDocument.decode('a', {}), isNull);
    expect(TaskDocument.decode('a', {'title': 42}), isNull);
    expect(TaskDocument.decode('a', {'title': '  '}), isNull);
  });
}
