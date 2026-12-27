# Lista de tarefas

[![CI](https://github.com/danielrgb23/to_do_list_test_fibbo/actions/workflows/ci.yml/badge.svg)](https://github.com/danielrgb23/to_do_list_test_fibbo/actions/workflows/ci.yml)

> **In English:** an offline-first to-do app built with Flutter. Tasks live in SQLite and sync to Firestore when the user signs in, with a tested conflict policy. "Smart capture" turns free text into tasks the user reviews before saving: local rules by default, Gemini optional.

App de tarefas em Flutter que funciona sem conta e sem conexão. Com uma conta, as
mesmas tarefas ficam disponíveis em mais de um aparelho.

| Lista agrupada | Captura inteligente | Tema escuro |
| --- | --- | --- |
| ![Lista de tarefas agrupada por prioridade](docs/images/lista.png) | ![Revisão das tarefas sugeridas pela captura](docs/images/captura.png) | ![Lista de tarefas no tema escuro](docs/images/escuro.png) |

As imagens são geradas pelo código em `tool/screenshots`, com dados de exemplo.

## O que o app faz

- Cria, edita, conclui e exclui tarefas, com opção de desfazer a exclusão.
- Prioridade e data de vencimento, com destaque para as atrasadas.
- Filtro e agrupamento por prioridade; tema claro e escuro.
- Uso sem conta, com tudo guardado no aparelho.
- Login e cadastro por e-mail e senha, com redefinição de senha.
- Sincronização com o Firestore ao abrir, ao editar e ao puxar a lista.
- Tarefas criadas sem conta podem ser levadas para a conta, se o usuário quiser.
- Captura inteligente: texto livre vira uma lista de tarefas para revisar.

## Como rodar

```bash
git clone https://github.com/danielrgb23/to_do_list_test_fibbo.git && cd to_do_list_test_fibbo
flutter pub get
flutter run
```

Requer Flutter 3.50 ou mais novo. Se o Firebase não iniciar, o app abre direto no
modo sem conta.

## Arquitetura

```mermaid
flowchart LR
  UI[Telas e provedores] --> D[Domínio: contratos e regra de conflito]
  R[Repositório de tarefas] -. implementa .-> D
  C[Captura: demo ou Gemini] -. implementa .-> D
  A[Firebase Auth] -. implementa .-> D
  R --> L[(SQLite)]
  R <-->|sincroniza| F[(Firestore)]
```

- `lib/domain`: modelos, contratos e a função que decide conflitos. Não depende de Flutter nem de Firebase.
- `lib/data`: SQLite, Firestore, autenticação e captura.
- `lib/presentation`: telas e estado, com `provider`.
- `lib/app/dependencies.dart`: monta as implementações reais.

Toda alteração é gravada primeiro no SQLite e marcada como pendente até a nuvem
confirmar. Quando dois aparelhos mudam a mesma tarefa, vence a edição mais
recente. As razões estão em [docs/adr](docs/adr).

## Captura inteligente

"Amanhã pagar a luz, urgente, e comprar pão" vira duas tarefas: "Pagar a luz",
com prioridade alta e vencimento amanhã, e "Comprar pão". Nada é salvo antes da
confirmação.

| Modo | Como ativar | Rede | Custo |
| --- | --- | --- | --- |
| Demonstração (padrão) | nada a fazer | não usa | nenhum |
| Gemini | `--dart-define=AI_PROVIDER=gemini` | envia o texto ao Google | cota do projeto Firebase |

O modo demonstração não usa modelo de IA. São regras fixas em português, e a tela
avisa isso. A lista do que ele entende está na [spec](docs/specs/captura-inteligente.md).

O modo Gemini usa o Firebase AI Logic com a Gemini Developer API. Antes, é preciso
ativar o AI Logic e o App Check no console do projeto e, em builds de debug,
registrar o token de depuração do App Check
([guia oficial](https://firebase.google.com/docs/ai-logic/get-started?platform=flutter)).
O Google permite começar sem custo; limites e preços podem mudar, então confira
antes de publicar. O modelo padrão é `gemini-3.5-flash-lite`, e
`--dart-define=GEMINI_MODEL=...` troca por outro.

A resposta do modelo segue um esquema JSON e é validada de novo no app. Se vier
fora do formato, é descartada por inteiro.

## Regras do Firestore

O arquivo [`firestore.rules`](firestore.rules) limita cada pessoa a `users/{uid}` e
ao que está abaixo. **Ele não entra em vigor sozinho:** o dono do projeto precisa
publicá-lo.

```bash
firebase deploy --only firestore:rules --project <id-do-projeto>
```

Os arquivos `firebase_options.dart` e `google-services.json` identificam o app no
Firebase e não são segredos. Quem protege os dados são as regras acima.

## Testes e CI

```bash
flutter test
```

A cada push, o GitHub Actions verifica formatação e análise estática, roda os
testes, compila o APK de debug e testa as regras no emulador do Firestore. Os
testes cobrem, entre outros pontos:

- migração de um banco da versão antiga, linha por linha;
- dois aparelhos editando, excluindo e criando tarefas sem conexão;
- queda da rede no meio do envio e edição feita durante a sincronização;
- respostas malformadas do modelo;
- contraste, tamanho de toque e rótulos nas telas principais, nos dois temas.

## Limitações

- Só o Android é compilado no CI. O projeto iOS não foi verificado; Windows, Linux, macOS e web não têm configuração do Firebase.
- O modo Gemini não tem teste contra o serviço real.
- Edições simultâneas da mesma tarefa mantêm só a mais recente, sem juntar campos.
- Cada sincronização lê a coleção inteira, o que atende uma lista pessoal, não milhares de tarefas.
- Não há exclusão de conta, tarefas recorrentes nem lembretes.
- O build de release ainda usa a assinatura de debug.

## Origem

O projeto nasceu como desafio técnico de um processo seletivo. Em dezembro de 2026
foi refeito com nova arquitetura, sincronização confiável, testes e a captura
inteligente.
