import 'package:flutter_test/flutter_test.dart';
import 'package:to_do_list/domain/task.dart';
import 'package:to_do_list/domain/task_merge.dart';

import '../support/fakes.dart';

void main() {
  final legacy = Task.unknownUpdate;

  MergePlan plan({
    List<Task> local = const [],
    List<Task> remote = const [],
  }) {
    return planMerge(
      local: local,
      remote: remote,
      now: at(30),
      newId: () => 'novo-id',
    );
  }

  group('as duas cópias têm data de edição', () {
    test('a edição local mais recente vence e é enviada', () {
      final result = plan(
        local: [task('a', title: 'Local', updatedAt: at(2))],
        remote: [task('a', title: 'Nuvem', updatedAt: at(1))],
      );

      expect(result.synced, isEmpty);
      expect(result.pending.single.title, 'Local');
      expect(result.pending.single.updatedAt, at(2));
    });

    test('a edição mais recente da nuvem vence', () {
      final result = plan(
        local: [task('a', title: 'Local', updatedAt: at(1))],
        remote: [task('a', title: 'Nuvem', updatedAt: at(2))],
      );

      expect(result.pending, isEmpty);
      expect(result.synced.single.title, 'Nuvem');
    });

    test('exclusão mais recente apaga nos outros aparelhos', () {
      final result = plan(
        local: [task('a', updatedAt: at(1))],
        remote: [task('a', title: '', isDeleted: true, updatedAt: at(2))],
      );

      expect(result.synced.single.isDeleted, isTrue);
    });

    test('edição mais recente que a exclusão traz a tarefa de volta', () {
      final result = plan(
        local: [task('a', updatedAt: at(3))],
        remote: [task('a', title: '', isDeleted: true, updatedAt: at(2))],
      );

      expect(result.pending.single.isDeleted, isFalse);
    });

    test('empate com conteúdo diferente fica com a nuvem', () {
      final result = plan(
        local: [task('a', title: 'Local')],
        remote: [task('a', title: 'Nuvem')],
      );

      expect(result.synced.single.title, 'Nuvem');
      expect(result.pending, isEmpty);
    });

    test('cópias iguais não geram envio', () {
      final result = plan(local: [task('a')], remote: [task('a')]);

      expect(result.synced, hasLength(1));
      expect(result.pending, isEmpty);
    });
  });

  group('tarefa em um lado só', () {
    test('só local: é enviada', () {
      expect(plan(local: [task('a')]).pending.single.id, 'a');
    });

    test('só na nuvem: é gravada aqui', () {
      expect(plan(remote: [task('a')]).synced.single.id, 'a');
    });

    test('exclusão que este aparelho nunca viu é ignorada', () {
      final result = plan(remote: [task('a', isDeleted: true)]);

      expect(result.synced, isEmpty);
      expect(result.pending, isEmpty);
    });
  });

  group('registros de versões antigas', () {
    test('mesmo id com títulos diferentes: ficam as duas', () {
      final result = plan(
        local: [task('1', title: 'Celular', updatedAt: legacy)],
        remote: [task('1', title: 'Tablet', updatedAt: legacy)],
      );

      expect(
        {for (final task in result.pending) task.id: task.title},
        {'1': 'Tablet', 'novo-id': 'Celular'},
      );
    });

    test('mesmo título: vale a cópia local, como no backup antigo', () {
      final result = plan(
        local: [task('1', isCompleted: true, updatedAt: legacy)],
        remote: [task('1', updatedAt: legacy)],
      );

      expect(result.pending.single.id, '1');
      expect(result.pending.single.isCompleted, isTrue);
    });

    test('exclusão feita na versão antiga chega à nuvem sem o conteúdo', () {
      final result = plan(
        local: [task('1', isDeleted: true, updatedAt: legacy)],
        remote: [task('1', updatedAt: legacy)],
      );

      expect(result.pending.single.isDeleted, isTrue);
      expect(result.pending.single.title, isEmpty);
    });

    test('exclusão antiga não apaga outra tarefa que tem o mesmo id', () {
      final result = plan(
        local: [
          task('1', title: 'Celular', isDeleted: true, updatedAt: legacy),
        ],
        remote: [task('1', title: 'Tablet', updatedAt: legacy)],
      );

      expect(result.pending.single.title, 'Tablet');
      expect(result.pending.single.isDeleted, isFalse);
    });

    test('ganha data de edição, para poder ser renomeada sem duplicar', () {
      final migrated = plan(
        remote: [task('1', title: 'Antiga', updatedAt: legacy)],
      ).pending.single;
      expect(migrated.updatedAt, at(30));

      final result = plan(
        local: [migrated.copyWith(title: 'Renomeada', updatedAt: at(31))],
        remote: [migrated],
      );
      expect(result.pending.single.title, 'Renomeada');
      expect(result.synced, isEmpty);
    });
  });
}
