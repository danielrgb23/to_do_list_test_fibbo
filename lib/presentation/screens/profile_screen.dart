import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../domain/auth_repository.dart';
import '../providers/session_provider.dart';
import '../providers/task_provider.dart';
import '../widgets/feedback.dart';
import '../widgets/sync_message.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isSigningOut = false;

  Future<void> _signOut() async {
    final session = context.read<SessionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _isSigningOut = true);
    try {
      final pending = await session.signOut();
      navigator.popUntil((route) => route.isFirst);
      if (pending > 0) {
        messenger.showMessage(
          '${describePending(pending)}. Fica guardado neste aparelho e segue '
          'para a nuvem no próximo login.',
        );
      }
    } on AuthException catch (error) {
      messenger.showMessage(error.failure.message);
    } finally {
      if (mounted) setState(() => _isSigningOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionProvider>().user;
    final tasks = context.watch<TaskProvider>();
    final isSyncing = tasks.syncStatus == SyncStatus.running;
    final guestTasks = tasks.guestTaskCount;
    final name = user?.name ?? '';

    return Scaffold(
      appBar: AppBar(title: const Text('Conta')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          ListTile(
            leading: const Icon(Icons.account_circle_outlined),
            title: Text(name.isEmpty ? 'Sem nome' : name),
            subtitle: Text(user?.email ?? ''),
          ),
          ListTile(
            leading: const Icon(Icons.cloud_outlined),
            title: Text(_syncTitle(tasks)),
            subtitle: Text(describePending(tasks.pendingCount)),
            trailing: isSyncing
                ? const CircularProgressIndicator(
                    semanticsLabel: 'Sincronizando',
                  )
                : TextButton(
                    onPressed: _isSigningOut ? null : tasks.sync,
                    child: const Text('Sincronizar'),
                  ),
          ),
          if (tasks.unreadableDocuments > 0)
            ListTile(
              leading: const Icon(Icons.warning_amber_outlined),
              title: Text(
                'Documentos ignorados na nuvem: ${tasks.unreadableDocuments}',
              ),
              subtitle: const Text(
                'Estão em um formato que o app não reconhece. '
                'Nada foi apagado.',
              ),
            ),
          if (guestTasks > 0)
            ListTile(
              leading: const Icon(Icons.move_to_inbox_outlined),
              title: const Text('Trazer tarefas criadas sem conta'),
              subtitle: Text('Neste aparelho: $guestTasks'),
              onTap: () => saveOrWarn(
                ScaffoldMessenger.of(context),
                tasks.importGuestTasks,
              ),
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout),
            title: Text(_isSigningOut ? 'Saindo…' : 'Sair'),
            enabled: !_isSigningOut,
            onTap: _signOut,
          ),
        ],
      ),
    );
  }

  static String _syncTitle(TaskProvider tasks) => switch (tasks.syncStatus) {
    SyncStatus.idle => 'Ainda não sincronizado',
    SyncStatus.running => 'Sincronizando…',
    SyncStatus.done => 'Sincronizado',
    SyncStatus.failed => describeSyncFailure(tasks.syncFailure),
  };
}
