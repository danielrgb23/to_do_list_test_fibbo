import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../domain/task.dart';
import '../providers/task_provider.dart';
import '../widgets/due_date.dart';
import '../widgets/feedback.dart';
import '../widgets/priority_field.dart';

/// Cria uma tarefa ou edita [task].
class AddTaskScreen extends StatefulWidget {
  const AddTaskScreen({super.key, this.task});

  final Task? task;

  @override
  State<AddTaskScreen> createState() => _AddTaskScreenState();
}

class _AddTaskScreenState extends State<AddTaskScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.task?.title);
  late final _description = TextEditingController(
    text: widget.task?.description,
  );
  late TaskPriority _priority = widget.task?.priority ?? TaskPriority.medium;
  late DateTime? _dueDate = widget.task?.dueDate;
  bool _isSaving = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final provider = context.read<TaskProvider>();
    final navigator = Navigator.of(context);
    final task = widget.task;
    final title = _title.text.trim();
    final description = _description.text.trim();

    final saved = await saveOrWarn(ScaffoldMessenger.of(context), () {
      if (task == null) {
        return provider.addAll([
          TaskDraft(
            title: title,
            description: description,
            priority: _priority,
            dueDate: _dueDate,
          ),
        ]);
      }
      return provider.updateTask(
        task.copyWith(
          title: title,
          description: description,
          priority: _priority,
          dueDate: () => _dueDate,
        ),
      );
    });

    if (!mounted) return;
    if (saved) {
      navigator.pop();
    } else {
      setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.task == null;
    return Scaffold(
      appBar: AppBar(title: Text(isNew ? 'Nova tarefa' : 'Editar tarefa')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _title,
              autofocus: isNew,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Título'),
              validator: (value) => (value ?? '').trim().isEmpty
                  ? 'O título é obrigatório'
                  : null,
            ),
            const SizedBox(height: 16),
            PriorityField(
              value: _priority,
              onChanged: (value) => setState(() => _priority = value),
            ),
            const SizedBox(height: 16),
            DueDateField(
              value: _dueDate,
              onChanged: (value) => setState(() => _dueDate = value),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _description,
              minLines: 3,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Descrição',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _isSaving ? null : _save,
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}
