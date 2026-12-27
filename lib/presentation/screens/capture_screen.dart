import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../domain/ai_assistant.dart';
import '../providers/capture_provider.dart';
import '../providers/task_provider.dart';
import '../widgets/due_date.dart';
import '../widgets/feedback.dart';
import '../widgets/notice_card.dart';
import '../widgets/priority_field.dart';

/// Texto livre, sugestão de tarefas, revisão e confirmação.
class CaptureScreen extends StatelessWidget {
  const CaptureScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => CaptureProvider(context.read<AiAssistant>()),
      child: const _CaptureView(),
    );
  }
}

class _CaptureView extends StatefulWidget {
  const _CaptureView();

  @override
  State<_CaptureView> createState() => _CaptureViewState();
}

class _CaptureViewState extends State<_CaptureView> {
  static const int _maxLength = 1000;

  final _text = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final drafts = context.read<CaptureProvider>().confirmedDrafts;
    if (drafts == null) return;
    final tasks = context.read<TaskProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _isSaving = true);
    final saved = await saveOrWarn(messenger, () => tasks.addAll(drafts));
    if (!mounted) return;
    if (!saved) {
      setState(() => _isSaving = false);
      return;
    }
    navigator.pop();
    messenger.showMessage(
      drafts.length == 1
          ? '1 tarefa adicionada.'
          : '${drafts.length} tarefas adicionadas.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final capture = context.watch<CaptureProvider>();
    final isRunning = capture.status == CaptureStatus.running;
    final count = capture.items.length;

    return Scaffold(
      appBar: AppBar(title: const Text('Captura inteligente')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _ModeNotice(capture.mode),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: TextField(
              controller: _text,
              enabled: !isRunning,
              minLines: 3,
              maxLines: 8,
              maxLength: _maxLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'O que você precisa fazer?',
                hintText: 'Amanhã pagar a luz, urgente, e comprar pão',
                alignLabelWithHint: true,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ValueListenableBuilder(
              valueListenable: _text,
              builder: (context, value, _) {
                final canSend = !isRunning && value.text.trim().isNotEmpty;
                return FilledButton.tonal(
                  onPressed: canSend
                      ? () => capture.capture(value.text.trim())
                      : null,
                  child: Text(isRunning ? 'Organizando…' : 'Organizar'),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          switch (capture.status) {
            CaptureStatus.idle => const SizedBox.shrink(),
            CaptureStatus.running => const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Organizando o texto',
              ),
            ),
            CaptureStatus.failed => _Failure(
              capture.failure!,
              onRetry: () => capture.capture(_text.text.trim()),
            ),
            CaptureStatus.review when count == 0 => const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Nenhuma tarefa encontrada nesse texto.',
                textAlign: TextAlign.center,
              ),
            ),
            CaptureStatus.review => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'Revise antes de salvar',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                for (final item in capture.items)
                  _DraftCard(key: ValueKey(item.key), item: item),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton(
                    onPressed: _isSaving || capture.confirmedDrafts == null
                        ? null
                        : _confirm,
                    child: Text(
                      count == 1
                          ? 'Adicionar 1 tarefa'
                          : 'Adicionar $count tarefas',
                    ),
                  ),
                ),
              ],
            ),
          },
        ],
      ),
    );
  }
}

class _ModeNotice extends StatelessWidget {
  const _ModeNotice(this.mode);

  final AiMode mode;

  @override
  Widget build(BuildContext context) {
    return switch (mode) {
      AiMode.demo => const NoticeCard(
        icon: Icons.science_outlined,
        message:
            'Modo demonstração: regras simples em português, sem modelo de IA. '
            'O texto não sai do aparelho.',
      ),
      AiMode.gemini => const NoticeCard(
        icon: Icons.auto_awesome_outlined,
        message:
            'Modo Gemini: o texto é enviado ao Google para virar tarefas. '
            'Evite incluir senhas e dados sensíveis.',
      ),
    };
  }
}

class _Failure extends StatelessWidget {
  const _Failure(this.failure, {required this.onRetry});

  final AiFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        spacing: 12,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(failure.message, textAlign: TextAlign.center),
          ),
          OutlinedButton(
            onPressed: onRetry,
            child: const Text('Tentar de novo'),
          ),
        ],
      ),
    );
  }
}

class _DraftCard extends StatelessWidget {
  const _DraftCard({super.key, required this.item});

  final CaptureItem item;

  @override
  Widget build(BuildContext context) {
    final capture = context.read<CaptureProvider>();
    final draft = item.draft;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: draft.title,
                    decoration: InputDecoration(
                      labelText: 'Título',
                      errorText: draft.title.trim().isEmpty
                          ? 'O título é obrigatório'
                          : null,
                    ),
                    onChanged: (title) =>
                        capture.edit(item.key, draft.copyWith(title: title)),
                  ),
                ),
                IconButton(
                  onPressed: () => capture.remove(item.key),
                  tooltip: 'Descartar sugestão',
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            if (draft.description.isNotEmpty) Text(draft.description),
            PriorityField(
              value: draft.priority,
              onChanged: (priority) =>
                  capture.edit(item.key, draft.copyWith(priority: priority)),
            ),
            DueDateField(
              value: draft.dueDate,
              onChanged: (dueDate) => capture.edit(
                item.key,
                draft.copyWith(dueDate: () => dueDate),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
