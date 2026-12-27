import 'package:flutter_test/flutter_test.dart';
import 'package:to_do_list/domain/ai_assistant.dart';
import 'package:to_do_list/domain/task.dart';
import 'package:to_do_list/presentation/providers/capture_provider.dart';

import '../support/fakes.dart';

void main() {
  late FakeAiAssistant ai;
  late CaptureProvider provider;

  setUp(() {
    ai = FakeAiAssistant(
      drafts: const [
        TaskDraft(title: 'Um'),
        TaskDraft(title: 'Dois'),
      ],
    );
    provider = CaptureProvider(ai);
    addTearDown(provider.dispose);
  });

  test('sugere, deixa editar e descartar', () async {
    await provider.capture('texto');
    expect(provider.status, CaptureStatus.review);

    final first = provider.items.first;
    provider
      ..edit(first.key, first.draft.copyWith(title: ' Editada '))
      ..remove(provider.items.last.key);

    expect(provider.confirmedDrafts!.single.title, 'Editada');
  });

  test('não confirma enquanto houver título em branco', () async {
    await provider.capture('texto');
    final first = provider.items.first;
    provider.edit(first.key, first.draft.copyWith(title: '  '));

    expect(provider.confirmedDrafts, isNull);
  });

  test(
    'uma falha limpa a sugestão anterior e permite tentar de novo',
    () async {
      await provider.capture('texto');
      ai.failure = AiFailure.network;
      await provider.capture('texto');

      expect(provider.status, CaptureStatus.failed);
      expect(provider.failure, AiFailure.network);
      expect(provider.confirmedDrafts, isNull);

      ai.failure = null;
      await provider.capture('texto');
      expect(provider.status, CaptureStatus.review);
      expect(provider.failure, isNull);
    },
  );
}
