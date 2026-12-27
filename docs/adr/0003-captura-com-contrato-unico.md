# 3. Captura inteligente com contrato único e modo demonstração padrão

Situação: aceita, dezembro de 2026

## Contexto

A captura transforma texto livre em tarefas. Um modelo de linguagem resolve bem,
mas custa, exige configuração do Firebase e pode devolver algo fora do formato.
Quem clona o repositório precisa conseguir usar o recurso sem nada disso.

## Decisão

- `AiAssistant` é uma interface do domínio com duas implementações: `demo`, com regras locais em português, e `gemini`, via Firebase AI Logic.
- `demo` é o padrão e a tela diz que não há modelo de IA envolvido.
- As duas passam pelo mesmo `CaptureSchema`. O esquema vai no pedido ao modelo e a resposta é validada de novo no app. Qualquer desvio descarta a resposta inteira.
- Se o build pede Gemini e a configuração falta, a tela mostra o erro. Não há troca silenciosa para o modo demonstração.
- Saída estruturada, e não chamada de função: o modelo não executa nada, só devolve dados para revisão.

## Consequências

- O recurso funciona offline, sem custo e com resultado previsível nos testes.
- As regras locais entendem um conjunto pequeno de expressões; o resto fica no título para o usuário corrigir.
- A qualidade das respostas do Gemini não é medida por teste automatizado.
