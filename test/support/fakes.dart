import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:to_do_list/domain/ai_assistant.dart';
import 'package:to_do_list/domain/auth_repository.dart';
import 'package:to_do_list/domain/task.dart';
import 'package:to_do_list/domain/task_repository.dart';

/// 30/12/2026, uma quarta-feira.
final DateTime wednesday = DateTime(2026, 12, 30);

/// Instante de teste, em minutos depois do meio-dia.
DateTime at(int minute) => DateTime(2026, 12, 30, 12, minute);

Task task(
  String id, {
  String? title,
  TaskPriority priority = TaskPriority.medium,
  bool isCompleted = false,
  bool isDeleted = false,
  DateTime? dueDate,
  DateTime? createdAt,
  DateTime? updatedAt,
}) {
  return Task(
    id: id,
    title: title ?? 'Tarefa $id',
    priority: priority,
    isCompleted: isCompleted,
    isDeleted: isDeleted,
    dueDate: dueDate,
    createdAt: createdAt ?? at(0),
    updatedAt: updatedAt ?? at(0),
  );
}

/// SQLite de verdade em uma pasta temporária. Cada chamada equivale a um
/// aparelho diferente.
DatabaseFactory newDevice() {
  final directory = Directory.systemTemp.createTempSync('tarefas_test');
  addTearDown(() => directory.deleteSync(recursive: true));
  return databaseFactoryFfi.sandbox(path: directory.path);
}

/// Repositório em memória, para testar provedores e telas.
class FakeTaskRepository implements TaskRepository {
  FakeTaskRepository({this.canSync = false, List<Task> tasks = const []}) {
    for (final task in tasks) {
      stored[task.id] = task;
    }
  }

  final Map<String, Task> stored = {};
  int pending = 0;
  int syncCalls = 0;

  /// Quando definidos, a operação falha com este erro.
  Object? loadError;
  Object? writeError;
  Object? syncError;

  @override
  final bool canSync;

  void _write(Task task) {
    if (writeError case final error?) throw error;
    stored[task.id] = task;
    if (canSync) pending++;
  }

  @override
  Future<List<Task>> loadTasks() async {
    if (loadError case final error?) throw error;
    return stored.values.where((task) => !task.isDeleted).toList();
  }

  @override
  Future<void> createAll(List<TaskDraft> drafts) async {
    for (final draft in drafts) {
      _write(
        Task(
          id: 'nova-${stored.length}',
          title: draft.title,
          description: draft.description,
          priority: draft.priority,
          dueDate: draft.dueDate,
          createdAt: at(stored.length),
          updatedAt: at(stored.length),
        ),
      );
    }
  }

  @override
  Future<void> update(Task task) async => _write(task);

  @override
  Future<void> delete(Task task) async =>
      _write(task.copyWith(isDeleted: true));

  @override
  Future<void> adopt(List<Task> tasks) async => tasks.forEach(_write);

  @override
  Future<int> countPending() async => pending;

  @override
  Future<SyncResult> sync() async {
    syncCalls++;
    if (syncError case final error?) throw error;
    pending = 0;
    return const SyncResult();
  }

  @override
  Future<void> clear() async => stored.clear();
}

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.currentUser, this.isAvailable = true});

  static const AppUser ana = AppUser(
    uid: 'ana',
    name: 'Ana',
    email: 'ana@example.com',
  );

  /// Quando definida, a próxima operação falha com ela.
  AuthFailure? failure;

  @override
  final bool isAvailable;

  @override
  AppUser? currentUser;

  void _maybeFail() {
    if (failure case final failure?) throw AuthException(failure);
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    _maybeFail();
    return currentUser = ana;
  }

  @override
  Future<AppUser> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    _maybeFail();
    return currentUser = ana;
  }

  @override
  Future<void> sendPasswordReset(String email) async => _maybeFail();

  @override
  Future<void> signOut() async {
    _maybeFail();
    currentUser = null;
  }
}

class FakeAiAssistant implements AiAssistant {
  FakeAiAssistant({this.mode = AiMode.demo, this.drafts = const []});

  List<TaskDraft> drafts;
  AiFailure? failure;

  @override
  final AiMode mode;

  @override
  Future<List<TaskDraft>> captureTasks(
    String text, {
    required DateTime today,
  }) async {
    if (failure case final failure?) throw AiException(failure);
    return drafts;
  }
}
