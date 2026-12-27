import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/task.dart';
import '../../domain/task_repository.dart';

enum LoadStatus { loading, ready, failed }

enum SyncStatus { idle, running, done, failed }

/// Lista de tarefas da conta aberta ou do modo sem conta.
class TaskProvider extends ChangeNotifier {
  TaskProvider({
    required this._guestTasks,
    required this._accountTasks,
    this._autoSyncDelay = const Duration(seconds: 3),
  }) : _repository = _guestTasks;

  final TaskRepository _guestTasks;
  final TaskRepository Function(String uid) _accountTasks;

  /// Espera antes de sincronizar uma alteração, para juntar várias seguidas.
  final Duration _autoSyncDelay;

  TaskRepository _repository;
  List<Task> _tasks = const [];
  LoadStatus _status = LoadStatus.loading;
  SyncStatus _syncStatus = SyncStatus.idle;
  SyncFailure? _syncFailure;
  int _pendingCount = 0;
  int _unreadableDocuments = 0;
  int _guestTaskCount = 0;
  Timer? _autoSync;
  bool _disposed = false;

  LoadStatus get status => _status;
  bool get isGuest => !_repository.canSync;

  List<Task> get pendingTasks => _where((task) => !task.isCompleted);
  List<Task> get completedTasks => _where((task) => task.isCompleted);

  SyncStatus get syncStatus => _syncStatus;

  /// Motivo da última falha, quando [syncStatus] é [SyncStatus.failed].
  SyncFailure? get syncFailure => _syncFailure;

  /// Alterações que ainda não chegaram à nuvem.
  int get pendingCount => _pendingCount;

  int get unreadableDocuments => _unreadableDocuments;

  /// Tarefas criadas sem conta neste aparelho, à espera de o usuário decidir
  /// se entram na conta aberta.
  int get guestTaskCount => isGuest ? 0 : _guestTaskCount;

  List<Task> _where(bool Function(Task) test) =>
      _tasks.where(test).toList()..sort(Task.compare);

  /// Troca de lista. [uid] nulo abre o modo sem conta.
  ///
  /// As tarefas locais aparecem primeiro; a nuvem é consultada em seguida, sem
  /// segurar a tela.
  Future<void> openAccount(String? uid) async {
    _autoSync?.cancel();
    _repository = uid == null ? _guestTasks : _accountTasks(uid);
    _tasks = const [];
    _syncStatus = SyncStatus.idle;
    _syncFailure = null;
    _pendingCount = 0;
    _unreadableDocuments = 0;
    _guestTaskCount = 0;
    await load();
    if (_repository.canSync) unawaited(sync());
  }

  Future<void> load() async {
    _status = LoadStatus.loading;
    notifyListeners();
    final repository = _repository;
    try {
      await _reload(repository);
      if (repository != _repository) return;
      _status = LoadStatus.ready;
    } on Object catch (error, stackTrace) {
      if (repository != _repository) return;
      _report(error, stackTrace, 'ao abrir as tarefas');
      _status = LoadStatus.failed;
    }
    notifyListeners();
  }

  /// Lança em caso de falha, para que o formulário continue aberto.
  Future<void> addAll(List<TaskDraft> drafts) =>
      _change((repository) => repository.createAll(drafts));

  Future<void> updateTask(Task task) =>
      _change((repository) => repository.update(task));

  Future<void> deleteTask(Task task) =>
      _change((repository) => repository.delete(task));

  /// Move para a conta as tarefas criadas sem conta.
  Future<void> importGuestTasks() {
    return _change((repository) async {
      await repository.adopt(await _guestTasks.loadTasks());
      // Só depois de gravadas na conta. Se o app fechar no meio, repetir a
      // operação não duplica, porque os ids são mantidos.
      await _guestTasks.clear();
    });
  }

  /// Sincroniza agora. Não lança: o resultado aparece em [syncStatus].
  Future<void> sync() async {
    final repository = _repository;
    if (!repository.canSync) return;
    _autoSync?.cancel();
    _syncStatus = SyncStatus.running;
    notifyListeners();

    SyncFailure? failure;
    var unreadableDocuments = _unreadableDocuments;
    try {
      final result = await repository.sync();
      unreadableDocuments = result.unreadableDocuments;
    } on SyncException catch (error) {
      failure = error.failure;
    } on Object catch (error, stackTrace) {
      _report(error, stackTrace, 'ao sincronizar');
      failure = SyncFailure.unknown;
    }
    if (repository != _repository) return;

    try {
      // Mesmo com falha: parte da nuvem pode já ter sido gravada aqui.
      await _reload(repository);
    } on Object catch (error, stackTrace) {
      _report(error, stackTrace, 'ao recarregar as tarefas');
      failure ??= SyncFailure.unknown;
    }
    if (repository != _repository) return;

    _unreadableDocuments = unreadableDocuments;
    _syncFailure = failure;
    _syncStatus = failure == null ? SyncStatus.done : SyncStatus.failed;
    notifyListeners();
  }

  /// Prepara a saída da conta: envia o que falta e apaga a cópia local.
  ///
  /// Se algo não foi enviado, a cópia fica no aparelho e é sincronizada no
  /// próximo login. Devolve quantas alterações ficaram nessa situação.
  Future<int> closeAccount() async {
    final repository = _repository;
    if (!repository.canSync) return 0;
    await sync();
    var pending = await repository.countPending();
    if (pending > 0 && _syncStatus == SyncStatus.done) {
      // Algo mudou enquanto a sincronização anterior terminava.
      await sync();
      pending = await repository.countPending();
    }
    if (pending == 0) await repository.clear();
    return pending;
  }

  Future<void> _change(
    Future<void> Function(TaskRepository repository) action,
  ) async {
    final repository = _repository;
    await action(repository);
    await _reload(repository);
    if (repository != _repository) return;
    notifyListeners();
    if (repository.canSync) {
      _autoSync?.cancel();
      _autoSync = Timer(_autoSyncDelay, () => unawaited(sync()));
    }
  }

  Future<void> _reload(TaskRepository repository) async {
    final tasks = await repository.loadTasks();
    final pendingCount = await repository.countPending();
    final guestTaskCount = repository.canSync
        ? (await _guestTasks.loadTasks()).length
        : 0;
    if (repository != _repository) return;
    _tasks = tasks;
    _pendingCount = pendingCount;
    _guestTaskCount = guestTaskCount;
  }

  void _report(Object error, StackTrace stackTrace, String context) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'to_do_list',
        context: ErrorDescription(context),
      ),
    );
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _autoSync?.cancel();
    super.dispose();
  }
}
