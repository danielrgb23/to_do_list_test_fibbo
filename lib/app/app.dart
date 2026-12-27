import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/ai_assistant.dart';
import '../presentation/providers/session_provider.dart';
import '../presentation/providers/task_provider.dart';
import '../presentation/screens/auth_screen.dart';
import '../presentation/screens/home_screen.dart';
import 'dependencies.dart';

class TodoApp extends StatefulWidget {
  const TodoApp({super.key, required this.dependencies});

  final Dependencies dependencies;

  @override
  State<TodoApp> createState() => _TodoAppState();
}

class _TodoAppState extends State<TodoApp> {
  late final TaskProvider _tasks = TaskProvider(
    guestTasks: widget.dependencies.guestTasks,
    accountTasks: widget.dependencies.accountTasks,
  );
  late final SessionProvider _session = SessionProvider(
    auth: widget.dependencies.auth,
    tasks: _tasks,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_session.start());
  }

  @override
  void dispose() {
    _session.dispose();
    _tasks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AiAssistant>.value(value: widget.dependencies.ai),
        ChangeNotifierProvider.value(value: _tasks),
        ChangeNotifierProvider.value(value: _session),
      ],
      child: MaterialApp(
        title: 'Tarefas',
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        locale: const Locale('pt', 'BR'),
        supportedLocales: const [Locale('pt', 'BR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Selector<SessionProvider, bool>(
          selector: (_, session) => session.isInside,
          builder: (_, isInside, _) =>
              isInside ? const HomeScreen() : const AuthScreen(),
        ),
      ),
    );
  }

  static ThemeData _theme(Brightness brightness) {
    return ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.blue,
        brightness: brightness,
      ),
      inputDecorationTheme: const InputDecorationThemeData(
        border: OutlineInputBorder(),
      ),
    );
  }
}
