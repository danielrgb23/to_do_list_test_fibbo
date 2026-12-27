# Spec: captura inteligente

## Contexto

Registrar três tarefas exige abrir o formulário três vezes. A captura recebe um
texto como "amanhã pagar a luz, urgente, e comprar pão" e propõe as tarefas já
separadas, com prioridade e vencimento.

## Requisitos

1. O usuário escreve até 1.000 caracteres e recebe de 0 a 20 sugestões.
2. Cada sugestão tem título (até 120 caracteres), prioridade, vencimento opcional e descrição opcional.
3. O usuário pode editar título, prioridade e vencimento, ou descartar a sugestão.
4. Nada é gravado antes do toque em "Adicionar". A gravação é única: entram todas ou nenhuma.
5. A tela informa o modo em uso e, no modo Gemini, que o texto é enviado ao Google.
6. Falha de rede, cota esgotada, resposta inválida e falta de configuração têm mensagens próprias e opção de tentar de novo. O texto digitado não se perde.

## Contrato

```json
{
  "tasks": [
    {
      "title": "Pagar a luz",
      "description": null,
      "priority": "high",
      "dueDate": "2026-12-31"
    }
  ]
}
```

`priority` aceita `high`, `medium` e `low`. `dueDate` é `AAAA-MM-DD` ou `null`, e
a data precisa existir.

## O que o modo demonstração entende

- Separação por linha, ponto, ponto e vírgula, vírgula e por "e" antes de um verbo no infinitivo.
- Datas: hoje, amanhã, depois de amanhã, dias da semana, "semana que vem", "em 3 dias", "daqui a duas semanas", "dia 15", "15/01", "15/01/2027" e "15 de janeiro".
- Prioridade: "urgente", "importante", "o quanto antes", "sem pressa", "quando der", "não é urgente" e "prioridade alta/média/baixa".
- Hora citada vai para a descrição, porque a tarefa só guarda o dia.

## Critérios de aceite

- O exemplo do contexto gera "Pagar a luz" (alta, amanhã) e "Comprar pão" (média, sem data).
- "Comprar pão, leite e ovos" gera uma tarefa só.
- "Pagar a segunda via do boleto" não ganha data.
- Resposta fora do contrato não gera nenhuma sugestão e mostra o erro.
- Sair da tela sem confirmar não altera a lista.

## Fora de escopo

- Tarefas recorrentes, lembretes e hora do vencimento.
- Entrada por voz ou imagem.
- Editar ou concluir tarefas existentes por texto.
- Avaliação automática da qualidade das respostas do Gemini.
