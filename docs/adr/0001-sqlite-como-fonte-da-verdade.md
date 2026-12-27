# 1. SQLite como fonte da verdade, nuvem por sincronização

Situação: aceita, dezembro de 2026

## Contexto

O app precisa funcionar sem conta e sem conexão. Na primeira versão, a nuvem
era um backup manual: um documento por vez, restauração sem espera e cópia local
apagada ao sair, mesmo quando o backup falhava. Tarefa editada pela tela de
edição perdia o `userId`, ficava fora do backup e sumia no logout.

## Decisão

- Toda leitura e escrita da interface usa o SQLite. Cada linha tem a marca `isDirty` até a nuvem confirmar o recebimento.
- A sincronização lê a coleção inteira, junta as duas cópias em uma transação do SQLite e envia só o que está pendente, em transações do Firestore de até 100 tarefas.
- Envio por transação, e não por `WriteBatch`: sem conexão, a transação falha; o lote ficaria em uma fila interna do Firestore, fora do controle do app. A transação também confere, no mesmo passo, se outro aparelho gravou algo mais novo.
- O cache em disco do Firestore fica desligado, para não haver uma segunda cópia das tarefas depois do logout.
- Sair da conta só apaga a cópia local quando não há nada pendente.

## Alternativas

- **Só Firestore, com o cache dele.** Menos código, mas o modo sem conta exigiria outro armazenamento e o app dependeria do Firebase para abrir.
- **Leitura incremental por data.** Reduz leituras, mas depende do relógio dos aparelhos para não pular alterações.

## Consequências

- O app abre e funciona sem Firebase.
- Cada sincronização custa uma leitura por tarefa guardada, inclusive as excluídas. É adequado a uma lista pessoal; com milhares de tarefas seria preciso rever.
- Não há atualização em tempo real: mudanças de outro aparelho chegam ao abrir o app, ao puxar a lista ou depois de uma edição.
