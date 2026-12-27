import 'package:flutter/foundation.dart';

import '../../domain/ai_assistant.dart';
import '../../domain/task.dart';

enum CaptureStatus { idle, running, review, failed }

/// Um rascunho em revisão. A chave mantém o cartão certo na tela quando outro
/// é removido.
class CaptureItem {
  const CaptureItem(this.key, this.draft);

  final int key;
  final TaskDraft draft;
}

/// Etapas da captura: texto, sugestão, revisão. Nada aqui grava tarefas.
class CaptureProvider extends ChangeNotifier {
  CaptureProvider(this._ai, {this._now = DateTime.now});

  final AiAssistant _ai;
  final DateTime Function() _now;

  CaptureStatus _status = CaptureStatus.idle;
  AiFailure? _failure;
  List<CaptureItem> _items = const [];
  int _nextKey = 0;
  bool _disposed = false;

  AiMode get mode => _ai.mode;
  CaptureStatus get status => _status;
  AiFailure? get failure => _failure;
  List<CaptureItem> get items => _items;

  /// Rascunhos prontos para gravar, ou `null` se algum estiver sem título.
  List<TaskDraft>? get confirmedDrafts {
    if (_items.isEmpty) return null;
    if (_items.any((item) => item.draft.title.trim().isEmpty)) return null;
    return [
      for (final item in _items)
        item.draft.copyWith(title: item.draft.title.trim()),
    ];
  }

  Future<void> capture(String text) async {
    if (_status == CaptureStatus.running) return;
    _status = CaptureStatus.running;
    _failure = null;
    _items = const [];
    notifyListeners();
    try {
      final drafts = await _ai.captureTasks(text, today: _now());
      _items = [for (final draft in drafts) CaptureItem(_nextKey++, draft)];
      _status = CaptureStatus.review;
    } on AiException catch (error) {
      _failure = error.failure;
      _status = CaptureStatus.failed;
    }
    notifyListeners();
  }

  void edit(int key, TaskDraft draft) {
    _items = [
      for (final item in _items)
        item.key == key ? CaptureItem(key, draft) : item,
    ];
    notifyListeners();
  }

  void remove(int key) {
    _items = _items.where((item) => item.key != key).toList();
    if (_items.isEmpty) _status = CaptureStatus.idle;
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
