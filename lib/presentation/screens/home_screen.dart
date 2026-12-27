import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../domain/task.dart';
import '../providers/session_provider.dart';
import '../providers/task_provider.dart';
import '../widgets/feedback.dart';
import '../widgets/notice_card.dart';
import '../widgets/priority_field.dart';
import '../widgets/sync_message.dart';
import '../widgets/task_card.dart';
import 'add_task_screen.dart';
import 'auth_screen.dart';
import 'capture_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  TaskPriority? _filter;
  bool _isGrouped = false;
  bool _hidesImport = false;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Tarefas'),
          actions: [
            IconButton(
              tooltip: _isGrouped
                  ? 'Mostrar em lista única'
                  : 'Agrupar por prioridade',
              isSelected: _isGrouped,
              onPressed: () => setState(() => _isGrouped = !_isGrouped),
              icon: const Icon(Icons.view_agenda_outlined),
              selectedIcon: const Icon(Icons.view_agenda),
            ),
            _FilterButton(
              value: _filter,
              onChanged: (value) => setState(() => _filter = value),
            ),
            const _AccountButton(),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Pendentes'),
              Tab(text: 'Concluídas'),
            ],
          ),
        ),
        body: Column(
          children: [
            _Notices(
              hidesImport: _hidesImport,
              onHideImport: () => setState(() => _hidesImport = true),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _TaskList(filter: _filter, isGrouped: _isGrouped),
                  _TaskList(
                    showCompleted: true,
                    filter: _filter,
                    isGrouped: _isGrouped,
                  ),
                ],
              ),
            ),
          ],
        ),
        floatingActionButton: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 12,
          children: [
            FloatingActionButton.extended(
              heroTag: 'captura',
              onPressed: () => _open(context, const CaptureScreen()),
              icon: const Icon(Icons.auto_awesome_outlined),
              label: const Text('Captura inteligente'),
            ),
            FloatingActionButton.extended(
              heroTag: 'nova',
              onPressed: () => _open(context, const AddTaskScreen()),
              icon: const Icon(Icons.add),
              label: const Text('Nova tarefa'),
            ),
          ],
        ),
      ),
    );
  }
}

void _open(BuildContext context, Widget screen) {
  unawaited(
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen)),
  );
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.value, required this.onChanged});

  final TaskPriority? value;
  final ValueChanged<TaskPriority?> onChanged;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      menuChildren: [
        for (final option in [null, ...TaskPriority.values])
          MenuItemButton(
            onPressed: () => onChanged(option),
            leadingIcon: Icon(
              option == value
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
            ),
            child: Text(option?.label ?? 'Todas'),
          ),
      ],
      builder: (context, controller, _) => IconButton(
        tooltip: value == null
            ? 'Filtrar por prioridade'
            : 'Filtro: prioridade ${value!.label.toLowerCase()}',
        isSelected: value != null,
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        icon: const Icon(Icons.filter_alt_outlined),
        selectedIcon: const Icon(Icons.filter_alt),
      ),
    );
  }
}

class _AccountButton extends StatelessWidget {
  const _AccountButton();

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>();
    if (!session.isCloudAvailable) return const SizedBox.shrink();
    final isSignedIn = session.user != null;
    return IconButton(
      tooltip: isSignedIn ? 'Conta' : 'Entrar em uma conta',
      onPressed: () => _open(
        context,
        isSignedIn ? const ProfileScreen() : const AuthScreen(),
      ),
      icon: Icon(isSignedIn ? Icons.account_circle : Icons.login),
    );
  }
}

/// Avisos que pedem atenção: nuvem indisponível, falha ao sincronizar e
/// tarefas criadas antes do login.
class _Notices extends StatelessWidget {
  const _Notices({required this.hidesImport, required this.onHideImport});

  final bool hidesImport;
  final VoidCallback onHideImport;

  @override
  Widget build(BuildContext context) {
    final tasks = context.watch<TaskProvider>();
    final isCloudAvailable = context.select<SessionProvider, bool>(
      (session) => session.isCloudAvailable,
    );
    final guestTasks = tasks.guestTaskCount;

    return Column(
      children: [
        if (!isCloudAvailable)
          const NoticeCard(
            icon: Icons.cloud_off_outlined,
            message:
                'Login e nuvem indisponíveis agora. '
                'Suas tarefas ficam salvas neste aparelho.',
          ),
        if (tasks.syncStatus == SyncStatus.failed)
          NoticeCard(
            icon: Icons.sync_problem_outlined,
            message:
                '${describeSyncFailure(tasks.syncFailure)} '
                '${describePending(tasks.pendingCount)}.',
            actions: [
              TextButton(
                onPressed: tasks.sync,
                child: const Text('Tentar de novo'),
              ),
            ],
          ),
        if (guestTasks > 0 && !hidesImport)
          NoticeCard(
            icon: Icons.move_to_inbox_outlined,
            message: guestTasks == 1
                ? 'Há 1 tarefa criada sem conta neste aparelho.'
                : 'Há $guestTasks tarefas criadas sem conta neste aparelho.',
            actions: [
              TextButton(
                onPressed: onHideImport,
                child: const Text('Agora não'),
              ),
              TextButton(
                onPressed: () => saveOrWarn(
                  ScaffoldMessenger.of(context),
                  tasks.importGuestTasks,
                ),
                child: const Text('Trazer para a conta'),
              ),
            ],
          ),
      ],
    );
  }
}

class _TaskList extends StatelessWidget {
  const _TaskList({
    required this.filter,
    required this.isGrouped,
    this.showCompleted = false,
  });

  final TaskPriority? filter;
  final bool isGrouped;
  final bool showCompleted;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaskProvider>();
    switch (provider.status) {
      case LoadStatus.loading:
        return const Center(
          child: CircularProgressIndicator(semanticsLabel: 'Carregando'),
        );
      case LoadStatus.failed:
        return _Message(
          'Não foi possível abrir as tarefas deste aparelho.',
          action: FilledButton(
            onPressed: provider.load,
            child: const Text('Tentar de novo'),
          ),
        );
      case LoadStatus.ready:
        break;
    }

    final all = showCompleted ? provider.completedTasks : provider.pendingTasks;
    final tasks = filter == null
        ? all
        : all.where((task) => task.priority == filter).toList();
    final Widget content;
    if (tasks.isEmpty) {
      content = _Message(_emptyMessage(hasOthers: all.isNotEmpty));
    } else {
      // A lista já vem ordenada por prioridade: agrupar é só intercalar os
      // títulos.
      final rows = <Object>[];
      for (final (index, task) in tasks.indexed) {
        final startsGroup =
            index == 0 || tasks[index - 1].priority != task.priority;
        if (isGrouped && startsGroup) rows.add(task.priority);
        rows.add(task);
      }
      content = ListView.builder(
        // Espaço para os botões flutuantes não cobrirem a última tarefa.
        padding: const EdgeInsets.only(top: 8, bottom: 160),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: rows.length,
        itemBuilder: (context, index) => switch (rows[index]) {
          final Task task => _buildCard(context, task),
          final Object priority => _GroupTitle(priority as TaskPriority),
        },
      );
    }

    if (provider.isGuest) return content;
    return RefreshIndicator(onRefresh: provider.sync, child: content);
  }

  String _emptyMessage({required bool hasOthers}) {
    if (hasOthers) return 'Nenhuma tarefa com essa prioridade.';
    return showCompleted
        ? 'Nenhuma tarefa concluída.'
        : 'Nenhuma tarefa pendente.';
  }

  Widget _buildCard(BuildContext context, Task task) {
    final provider = context.read<TaskProvider>();
    final messenger = ScaffoldMessenger.of(context);
    return TaskCard(
      key: ValueKey(task.id),
      task: task,
      onOpen: () => _open(context, AddTaskScreen(task: task)),
      onToggle: (value) => saveOrWarn(
        messenger,
        () => provider.updateTask(task.copyWith(isCompleted: value)),
      ),
      onDelete: () async {
        final deleted = await saveOrWarn(
          messenger,
          () => provider.deleteTask(task),
        );
        if (!deleted) return;
        messenger.showMessage(
          'Tarefa excluída.',
          action: SnackBarAction(
            label: 'Desfazer',
            onPressed: () =>
                saveOrWarn(messenger, () => provider.updateTask(task)),
          ),
        );
      },
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.priority);

  final TaskPriority priority;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Semantics(
        header: true,
        child: Text(
          'Prioridade ${priority.label.toLowerCase()}',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: priorityColor(context, priority),
          ),
        ),
      ),
    );
  }
}

/// Mensagem centralizada que ainda aceita o gesto de puxar para atualizar.
class _Message extends StatelessWidget {
  const _Message(this.text, {this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 16,
              children: [
                Text(text, textAlign: TextAlign.center),
                ?action,
              ],
            ),
          ),
        ),
      ],
    );
  }
}
