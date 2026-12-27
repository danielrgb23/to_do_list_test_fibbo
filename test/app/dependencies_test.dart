import 'package:flutter_test/flutter_test.dart';
import 'package:to_do_list/app/dependencies.dart';
import 'package:to_do_list/domain/ai_assistant.dart';
import 'package:to_do_list/domain/task.dart';

import '../support/fakes.dart';

void main() {
  Future<Dependencies> createWithoutFirebase({String aiProvider = 'demo'}) {
    return Dependencies.create(
      initializeFirebase: () async => throw UnsupportedError('sem Firebase'),
      databases: newDevice(),
      aiProvider: aiProvider,
    );
  }

  test('falha do Firebase desliga a conta, não o app', () async {
    final dependencies = await createWithoutFirebase();

    expect(dependencies.auth.isAvailable, isFalse);
    expect(dependencies.auth.currentUser, isNull);
    await dependencies.guestTasks.createAll(const [TaskDraft(title: 'Ok')]);
    expect(await dependencies.guestTasks.loadTasks(), hasLength(1));
  });

  test('o padrão da captura é o modo demonstração', () async {
    expect((await createWithoutFirebase()).ai.mode, AiMode.demo);
  });

  for (final provider in ['gemini', 'outro']) {
    test(
      'AI_PROVIDER=$provider sem configuração não vira demonstração',
      () async {
        final ai = (await createWithoutFirebase(aiProvider: provider)).ai;

        expect(ai.mode, AiMode.gemini);
        expect(
          ai.captureTasks('texto', today: wednesday),
          throwsA(
            isA<AiException>().having(
              (e) => e.failure,
              'failure',
              AiFailure.notConfigured,
            ),
          ),
        );
      },
    );
  }
}
