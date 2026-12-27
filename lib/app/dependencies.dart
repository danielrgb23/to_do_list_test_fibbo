import 'dart:async';
import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:sqflite/sqflite.dart';

import '../data/ai/demo_ai_assistant.dart';
import '../data/ai/firebase_json_generator.dart';
import '../data/ai/gemini_ai_assistant.dart';
import '../data/firebase_auth_repository.dart';
import '../data/local/task_local_store.dart';
import '../data/offline_first_task_repository.dart';
import '../data/remote/firestore_task_store.dart';
import '../domain/ai_assistant.dart';
import '../domain/auth_repository.dart';
import '../domain/task_repository.dart';
import '../firebase_options.dart';

const String _aiProvider = String.fromEnvironment(
  'AI_PROVIDER',
  defaultValue: 'demo',
);
const String _geminiModel = String.fromEnvironment(
  'GEMINI_MODEL',
  defaultValue: 'gemini-3.5-flash-lite',
);

/// Tudo o que o app precisa de fora da interface, montado em um lugar só.
class Dependencies {
  const Dependencies({
    required this.auth,
    required this.guestTasks,
    required this.accountTasks,
    required this.ai,
  });

  final AuthRepository auth;
  final TaskRepository guestTasks;
  final TaskRepository Function(String uid) accountTasks;
  final AiAssistant ai;

  /// Monta as dependências reais. Uma falha do Firebase desliga conta e nuvem,
  /// mas não impede o uso sem conta.
  static Future<Dependencies> create({
    Future<void> Function() initializeFirebase = _initializeFirebase,
    DatabaseFactory? databases,
    String aiProvider = _aiProvider,
  }) async {
    final factory = databases ?? databaseFactory;
    final hasFirebase = await _succeeds('Firebase', initializeFirebase);

    return Dependencies(
      auth: hasFirebase
          ? FirebaseAuthRepository(FirebaseAuth.instance)
          : const UnavailableAuthRepository(),
      guestTasks: OfflineFirstTaskRepository(TaskLocalStore.guest(factory)),
      accountTasks: (uid) => OfflineFirstTaskRepository(
        TaskLocalStore.account(factory, uid),
        remote: FirestoreTaskStore(FirebaseFirestore.instance, uid: uid),
      ),
      ai: await _createAi(aiProvider, hasFirebase: hasFirebase),
    );
  }

  static Future<void> _initializeFirebase() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(const Duration(seconds: 10));
    // O SQLite já guarda as tarefas. O cache do Firestore seria uma segunda
    // cópia em disco, que continuaria lá depois de sair da conta.
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: false,
    );
  }

  static Future<AiAssistant> _createAi(
    String provider, {
    required bool hasFirebase,
  }) async {
    if (provider == 'demo') return const DemoAiAssistant();
    if (provider != 'gemini' || !hasFirebase) {
      return const UnconfiguredAiAssistant();
    }

    AiAssistant ai = const UnconfiguredAiAssistant();
    await _succeeds('Firebase AI Logic', () async {
      ai = GeminiAiAssistant(
        await createFirebaseJsonGenerator(model: _geminiModel),
      );
    });
    return ai;
  }

  static Future<bool> _succeeds(
    String name,
    Future<void> Function() initialize,
  ) async {
    try {
      await initialize();
      return true;
    } on Object catch (error, stackTrace) {
      // `Object` porque plataforma sem configuração lança `UnsupportedError`.
      log(
        'Não foi possível iniciar: $name',
        name: 'app',
        error: error,
        stackTrace: stackTrace,
      );
      return false;
    }
  }
}
