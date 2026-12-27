import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:to_do_list/app/app.dart';
import 'package:to_do_list/app/dependencies.dart';
import 'package:to_do_list/data/ai/demo_ai_assistant.dart';
import 'package:to_do_list/domain/ai_assistant.dart';
import 'package:to_do_list/domain/auth_repository.dart';
import 'package:to_do_list/domain/task.dart';
import 'package:to_do_list/domain/task_repository.dart';

import '../support/fakes.dart';

void main() {
  late FakeTaskRepository guest;
  late FakeTaskRepository account;

  setUp(() {
    guest = FakeTaskRepository();
    account = FakeTaskRepository(canSync: true);
  });

  Future<void> openApp(
    WidgetTester tester, {
    AuthRepository? auth,
    AiAssistant ai = const DemoAiAssistant(),
  }) async {
    await tester.pumpWidget(
      TodoApp(
        dependencies: Dependencies(
          auth: auth ?? FakeAuthRepository(isAvailable: false),
          guestTasks: guest,
          accountTasks: (_) => account,
          ai: ai,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('sem Firebase, abre a lista e permite criar tarefa', (
    tester,
  ) async {
    await openApp(tester);
    expect(find.textContaining('nuvem indisponíveis'), findsOneWidget);
    expect(find.text('Nenhuma tarefa pendente.'), findsOneWidget);

    await tester.tap(find.text('Nova tarefa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.text('O título é obrigatório'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'Pagar a luz');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.text('Pagar a luz'), findsOneWidget);
  });

  testWidgets('falha ao gravar mantém o formulário aberto', (tester) async {
    await openApp(tester);
    await tester.tap(find.text('Nova tarefa'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Pagar a luz');
    guest.writeError = StateError('disco cheio');
    await tester.tap(find.text('Salvar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.takeException(), isStateError);
    expect(find.text('Pagar a luz'), findsOneWidget);
    expect(find.text('Não foi possível gravar no aparelho.'), findsOneWidget);
  });

  testWidgets('erro ao abrir o banco oferece nova tentativa', (tester) async {
    guest
      ..stored['a'] = task('a')
      ..loadError = StateError('banco corrompido');
    await openApp(tester);
    expect(tester.takeException(), isStateError);

    guest.loadError = null;
    await tester.tap(find.text('Tentar de novo'));
    await tester.pumpAndSettle();
    expect(find.text('Tarefa a'), findsOneWidget);
  });

  testWidgets('concluir, excluir e desfazer', (tester) async {
    guest.stored['a'] = task('a');
    await openApp(tester);

    await tester.tap(find.byTooltip('Excluir tarefa'));
    await tester.pumpAndSettle();
    expect(find.text('Tarefa a'), findsNothing);

    await tester.tap(find.text('Desfazer'));
    await tester.pumpAndSettle();
    expect(find.text('Tarefa a'), findsOneWidget);

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(find.text('Tarefa a'), findsNothing);
    await tester.tap(find.text('Concluídas'));
    await tester.pumpAndSettle();
    expect(find.text('Tarefa a'), findsOneWidget);
  });

  testWidgets('filtra e agrupa por prioridade', (tester) async {
    guest
      ..stored['a'] = task('a', priority: TaskPriority.high)
      ..stored['b'] = task('b', priority: TaskPriority.low);
    await openApp(tester);

    await tester.tap(find.byTooltip('Agrupar por prioridade'));
    await tester.pumpAndSettle();
    // Título do grupo e texto do cartão.
    expect(find.text('Prioridade alta'), findsNWidgets(2));

    await tester.tap(find.byTooltip('Filtrar por prioridade'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Baixa'));
    await tester.pumpAndSettle();
    expect(find.text('Tarefa a'), findsNothing);
    expect(find.text('Tarefa b'), findsOneWidget);
  });

  group('login', () {
    Future<void> submit(WidgetTester tester) async {
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'ana@example.com',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'segredo');
      await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
      await tester.pumpAndSettle();
    }

    testWidgets('mostra o erro e libera o formulário', (tester) async {
      final auth = FakeAuthRepository()
        ..failure = AuthFailure.invalidCredentials;
      await openApp(tester, auth: auth);
      await submit(tester);

      expect(find.text('E-mail ou senha incorretos.'), findsOneWidget);

      auth.failure = null;
      await submit(tester);
      expect(find.text('Nenhuma tarefa pendente.'), findsOneWidget);
    });

    testWidgets('oferece trazer as tarefas criadas sem conta', (tester) async {
      guest.stored['a'] = task('a');
      await openApp(tester, auth: FakeAuthRepository());
      await tester.tap(find.text('Continuar sem conta'));
      await tester.pumpAndSettle();
      expect(find.text('Tarefa a'), findsOneWidget);

      await tester.tap(find.byTooltip('Entrar em uma conta'));
      await tester.pumpAndSettle();
      await submit(tester);
      expect(find.text('Tarefa a'), findsNothing);

      await tester.tap(find.text('Trazer para a conta'));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.text('Tarefa a'), findsOneWidget);
      expect(guest.stored, isEmpty);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('sair sem conexão avisa o que ficou por enviar', (
      tester,
    ) async {
      account
        ..stored['a'] = task('a')
        ..pending = 1
        ..syncError = const SyncException(SyncFailure.offline);
      await openApp(
        tester,
        auth: FakeAuthRepository(currentUser: FakeAuthRepository.ana),
      );
      expect(find.textContaining('Sem conexão com a nuvem.'), findsOneWidget);

      await tester.tap(find.byTooltip('Conta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sair'));
      await tester.pumpAndSettle();

      expect(find.textContaining('1 alteração por enviar'), findsOneWidget);
      expect(find.text('Continuar sem conta'), findsOneWidget);
      expect(account.stored, hasLength(1));
    });
  });

  group('captura inteligente', () {
    Future<void> capture(WidgetTester tester, String text) async {
      await tester.tap(find.text('Captura inteligente'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, text);
      await tester.pump();
      await tester.tap(find.text('Organizar'));
      await tester.pumpAndSettle();
    }

    testWidgets('só grava depois da confirmação', (tester) async {
      tester.view.physicalSize = const Size(1200, 3600);
      addTearDown(tester.view.reset);
      await openApp(tester);
      await capture(tester, 'amanhã pagar a luz, urgente, e comprar pão');

      expect(find.textContaining('Modo demonstração'), findsOneWidget);
      expect(find.text('Vence: Amanhã'), findsOneWidget);
      expect(guest.stored, isEmpty);

      await tester.tap(find.byTooltip('Descartar sugestão').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Pagar a luz'),
        'Pagar a conta de luz',
      );
      await tester.pumpAndSettle();
      expect(guest.stored, isEmpty);

      await tester.tap(find.text('Adicionar 1 tarefa'));
      await tester.pumpAndSettle();
      final saved = guest.stored.values.single;
      expect(saved.title, 'Pagar a conta de luz');
      expect(saved.priority, TaskPriority.high);
      expect(find.text('Pagar a conta de luz'), findsOneWidget);
    });

    testWidgets('mostra a falha do Gemini sem fechar a tela', (tester) async {
      await openApp(
        tester,
        ai: FakeAiAssistant(mode: AiMode.gemini)
          ..failure = AiFailure.invalidResponse,
      );
      await capture(tester, 'pagar a luz');

      expect(find.textContaining('Modo Gemini'), findsOneWidget);
      expect(find.text(AiFailure.invalidResponse.message), findsOneWidget);
      expect(find.text('Tentar de novo'), findsOneWidget);
    });
  });

  for (final brightness in Brightness.values) {
    testWidgets('acessibilidade no tema ${brightness.name}', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final semantics = tester.ensureSemantics();
      Future<void> check() async {
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }

      guest
        ..stored['a'] = task(
          'a',
          priority: TaskPriority.high,
          dueDate: DateTime(2020),
        )
        ..stored['b'] = task('b', priority: TaskPriority.low);
      await openApp(tester, auth: FakeAuthRepository());
      await check();

      await tester.tap(find.text('Continuar sem conta'));
      await tester.pumpAndSettle();
      await check();

      await tester.tap(find.text('Nova tarefa'));
      await tester.pumpAndSettle();
      await check();
      semantics.dispose();
    });
  }
}
