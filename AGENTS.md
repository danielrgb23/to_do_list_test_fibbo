# Guia para agentes

Lista de tarefas em Flutter: funciona sem conexão, com conta e nuvem opcionais.

## Stack

- Flutter 3.50.4 / Dart 3.14, `material_ui` (Material 3) e `provider`.
- SQLite (`sqflite`) como fonte da verdade; Firebase Auth e Firestore opcionais.
- Captura inteligente: regras locais por padrão; Gemini (`firebase_ai`) por opção.

## Comandos

```bash
flutter pub get
dart format .
flutter analyze        # precisa terminar sem nenhum aviso
flutter test
flutter build apk --debug
cd tool/firestore_rules && npm ci && npm test   # regras; pede Java 25 e Node 22
```

## Estrutura

- `lib/domain`: modelos, contratos e a política de conflito. Sem Flutter e sem Firebase.
- `lib/data`: SQLite, Firestore, Firebase Auth e os dois modos da captura.
- `lib/presentation`: provedores, telas e componentes.
- `lib/app/dependencies.dart`: único lugar que monta as implementações reais.
- `docs/adr` e `docs/specs`: decisões e a spec da captura.

## Regras

- Toda escrita vai primeiro para o SQLite. Tela e provedor nunca falam com o Firebase.
- O app precisa abrir sem conta mesmo que o Firebase não inicie.
- Mudou a tabela: suba `_schemaVersion`, escreva a migração e um teste com o banco antigo.
- Mudou a regra de conflito: atualize `task_merge.dart`, os testes e o ADR 0002 juntos.
- A captura só sugere. Gravar exige confirmação do usuário, e toda resposta passa por `CaptureSchema`.
- O modo demonstração nunca pode se apresentar como modelo de IA.
- Importe `package:material_ui/material_ui.dart`, não `package:flutter/material.dart`.
- Textos da interface e comentários em português.

## Não edite

- `lib/firebase_options.dart`, `android/app/google-services.json` e o `applicationId`: estão ligados ao projeto Firebase do dono.
- `pubspec.lock` e os registros de plugins em `linux/`, `macos/` e `windows/`: são gerados.
