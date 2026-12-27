// Gera as imagens do README a partir das telas reais, com dados de exemplo.
//
//   flutter test --update-goldens tool/screenshots
//
// Fica fora de `test/` porque a imagem varia com a versão do Flutter e isso
// quebraria a verificação sem que houvesse um defeito.
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:to_do_list/app/app.dart';
import 'package:to_do_list/app/dependencies.dart';
import 'package:to_do_list/data/ai/demo_ai_assistant.dart';
import 'package:to_do_list/domain/calendar_date.dart';
import 'package:to_do_list/domain/task.dart';

import '../../test/support/fakes.dart';

void main() {
  final today = dateOnly(DateTime.now());

  setUpAll(() async {
    final fonts =
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
        'material_fonts';
    Future<void> load(String family, List<String> files) async {
      final loader = FontLoader(family);
      for (final file in files) {
        final bytes = File('$fonts/$file').readAsBytesSync();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await loader.load();
    }

    await load('Roboto', [
      'Roboto-Regular.ttf',
      'Roboto-Medium.ttf',
      'Roboto-Bold.ttf',
    ]);
    await load('MaterialIcons', ['MaterialIcons-Regular.otf']);
  });

  Future<void> openApp(
    WidgetTester tester, {
    required FakeAuthRepository auth,
    List<Task> guest = const [],
    List<Task> account = const [],
    Brightness brightness = Brightness.light,
  }) async {
    tester.view
      ..physicalSize = const Size(780, 1560)
      ..devicePixelRatio = 2;
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    // Em teste, o Flutter troca as sombras por um contorno preto.
    debugDisableShadows = false;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      TodoApp(
        dependencies: Dependencies(
          auth: auth,
          guestTasks: FakeTaskRepository(tasks: guest),
          accountTasks: (_) =>
              FakeTaskRepository(canSync: true, tasks: account),
          ai: const DemoAiAssistant(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> save(String name) async {
    await expectLater(
      find.byType(TodoApp),
      matchesGoldenFile('../../docs/images/$name.png'),
    );
    debugDisableShadows = true;
  }

  final examples = [
    task(
      '1',
      title: 'Pagar a conta de luz',
      priority: TaskPriority.high,
      dueDate: addDays(today, 1),
    ),
    task(
      '2',
      title: 'Enviar proposta ao cliente',
      priority: TaskPriority.high,
      dueDate: addDays(today, -2),
    ),
    task('3', title: 'Marcar consulta', dueDate: addDays(today, 9)),
    task('4', title: 'Organizar as fotos', priority: TaskPriority.low),
  ];

  testWidgets('lista', (tester) async {
    await openApp(
      tester,
      auth: FakeAuthRepository(currentUser: FakeAuthRepository.ana),
      account: examples,
    );
    await tester.tap(find.byTooltip('Agrupar por prioridade'));
    await tester.pumpAndSettle();
    await save('lista');
  });

  testWidgets('captura', (tester) async {
    await openApp(tester, auth: FakeAuthRepository());
    await tester.tap(find.text('Continuar sem conta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Captura inteligente'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).first,
      'amanhã pagar a luz, urgente, e comprar pão',
    );
    await tester.pump();
    await tester.tap(find.text('Organizar'));
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await save('captura');
  });

  testWidgets('tema escuro', (tester) async {
    await openApp(
      tester,
      auth: FakeAuthRepository(currentUser: FakeAuthRepository.ana),
      account: examples,
      guest: [task('5')],
      brightness: Brightness.dark,
    );
    await save('escuro');
  });
}
