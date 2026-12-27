# 2. Política de conflito entre aparelhos

Situação: aceita, dezembro de 2026

## Contexto

Dois aparelhos podem alterar a mesma tarefa sem conexão. Além disso, as versões
antigas usavam o id numérico do SQLite como id do documento. Como cada aparelho
contava a partir de 1, a tarefa 1 do celular e a do tablet eram tarefas
diferentes disputando o mesmo documento, e uma apagava a outra.

## Decisão

1. Tarefas novas usam UUID.
2. Vence a edição mais recente da tarefa inteira. Exclusão conta como edição. Empate fica com a nuvem.
3. A data de uma edição é sempre maior que a da versão que o aparelho já tinha, mesmo com o relógio atrasado.
4. Exclusão deixa uma marca sem conteúdo na nuvem, para que a tarefa não volte a partir de outro aparelho.
5. Registros antigos não têm data de edição. Se os títulos forem diferentes, ficam as duas tarefas. Se forem iguais, vale a cópia que tem data; sem data dos dois lados, vale a local, como no backup antigo.

A regra é uma função pura, `planMerge`, em `lib/domain/task_merge.dart`.

## Alternativas

- **Juntar campo a campo.** Preservaria mais em edições simultâneas, ao custo de guardar uma data por campo. Pouco ganho para uma tarefa com cinco campos.
- **Perguntar ao usuário.** Interrompe por algo raro em uma lista pessoal.

## Consequências

- Edições simultâneas da mesma tarefa perdem a mais antiga.
- Um relógio muito adiantado pode vencer uma edição feita depois em outro aparelho que ainda não sincronizou.
- Na passagem dos dados antigos pode aparecer uma tarefa repetida. Foi escolha: uma repetida se apaga, uma perdida não se recupera.
- O app antigo não lê os documentos novos. Todos os aparelhos precisam ser atualizados.
