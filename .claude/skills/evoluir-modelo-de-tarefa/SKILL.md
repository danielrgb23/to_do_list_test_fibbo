---
name: evoluir-modelo-de-tarefa
description: Adiciona, renomeia ou remove um campo da tarefa sem perder dados. Use sempre que a mudança tocar a classe Task, a tabela SQLite ou o documento do Firestore.
---

# Evoluir o modelo de tarefa

Um campo da tarefa existe em cinco lugares. Esquecer um deles não quebra a
compilação, mas perde dados na sincronização.

1. **Domínio**, `lib/domain/task.dart`: campo, `copyWith` e `hasSameContentAs`. Se o usuário informa o valor ao criar, inclua também em `TaskDraft`. Decida se `asTombstone` deve apagá-lo (em geral, sim).
2. **SQLite**, `lib/data/local/task_local_store.dart`: suba `_schemaVersion`; ajuste `_createTable`, `_toRow` e `_fromRow`. Em `onUpgrade`, trate cada versão de origem: hoje a única etapa é a de 1–6 para 7, e a próxima precisa rodar só quando `oldVersion` for 7.
3. **Firestore**, `lib/data/remote/task_document.dart`: `encode` e `decode`. O `decode` aceita documento sem o campo, porque outros aparelhos podem estar em uma versão anterior.
4. **Criação**, `createAll` em `lib/data/offline_first_task_repository.dart`.
5. **Interface**: `add_task_screen.dart` e `task_card.dart`. Se a captura deve preencher o campo, altere `CaptureSchema` (esquema e validação) e os dois modos.

## Testes obrigatórios

- Migração: crie o banco na versão anterior com dados, abra com o código novo e confira linha por linha. Siga o grupo "migração" de `test/data/task_local_store_test.dart`.
- Ida e volta do documento e leitura de documento sem o campo.
- Se o campo entra na decisão de conflito, um caso em `test/domain/task_merge_test.dart`.

Termine com `dart format .`, `flutter analyze` e `flutter test`.
