import '../../domain/task_repository.dart';

String describeSyncFailure(SyncFailure? failure) {
  return switch (failure) {
    SyncFailure.offline => 'Sem conexão com a nuvem.',
    SyncFailure.permissionDenied => 'A nuvem recusou o acesso a esta conta.',
    SyncFailure.unknown || null => 'Não foi possível sincronizar.',
  };
}

String describePending(int count) => switch (count) {
  0 => 'Nenhuma alteração por enviar',
  1 => '1 alteração por enviar',
  _ => '$count alterações por enviar',
};
