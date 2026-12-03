# Atividade A2 — Pipelines de agregação (guia de defesa)

> **Requisito:** "implementar 2 funcionalidades úteis para o sistema com pipelines bem diferentes".
> **Código:** final de [`03_consultas_exemplo.js`](03_consultas_exemplo.js) · **Visual:** aba **Documentos → Ver pipeline MongoDB** em [`docs/index.html`](../docs/index.html)
> **Observação do professor atendida:** "entender os pipelines". Este guia explica cada estágio, o que entra, o que sai e por quê.

---

## 1. O que é um pipeline de agregação

É uma **lista de estágios executados em ordem**. Os documentos da coleção entram no 1º estágio, cada estágio transforma o fluxo e passa adiante, e o último devolve o resultado, como uma linha de montagem:

```js
db.getSiblingDB("consentio").pacientes.aggregate([ { estágio 1 }, { estágio 2 }, … ])
```

| Estágio | O que faz com o fluxo | Quantidade de documentos |
|---|---|---|
| `$match` | filtra (como uma peneira) | diminui |
| `$unwind` | abre um array: 1 documento com N itens vira N documentos | aumenta |
| `$group` | junta documentos com a mesma chave `_id` e calcula (`$sum`, `$avg`, `$first`) | vira 1 por grupo |
| `$sort` | ordena (`1` crescente, `-1` decrescente) | igual |
| `$limit` | mantém os N primeiros | diminui |
| `$lookup` | busca documentos de **outra coleção** e coloca num array | igual (cada um ganha um array) |
| `$project` | escolhe, renomeia ou calcula campos (`_id: 0` esconde o `_id`) | igual |

**Regra de desempenho:** o `$match` vem primeiro, porque pode usar índice e reduz o volume antes dos estágios caros.

**Lembrete da modelagem:** cada paciente guarda tudo o que é dele. `ficha.anamnese.alergias` é um array de textos e `documentos[]` é um array de subdocumentos (os termos), **dentro** do paciente.

---

## 2. A2.1 — Top 5 alergias mais comuns

**Utilidade:** a clínica sabe quais alergias aparecem mais e se prepara, por exemplo com luvas sem látex e evitando dipirona.

```js
app.pacientes.aggregate([
  { $match: { "ficha.anamnese.alergias.0": { $exists: true } } },
  { $unwind: "$ficha.anamnese.alergias" },
  { $group: { _id: { $toLower: "$ficha.anamnese.alergias" }, total_pacientes: { $sum: 1 } } },
  { $sort: { total_pacientes: -1, _id: 1 } },
  { $limit: 5 },
  { $project: { _id: 0, alergia: "$_id", total_pacientes: 1 } },
])
```

| # | Estágio | Explicação | Entram → saem | Como fica um documento |
|---|---|---|---|---|
| 1 | `$match` | `"alergias.0"` é o 1º item do array; `$exists: true` = o array tem pelo menos 1 item | 4 → 2 | `{ nome: "Ana…", ficha: { anamnese: { alergias: ["dipirona"] } } }` |
| 2 | `$unwind` | abre o array; o campo deixa de ser lista e vira **um texto** | 2 → 2 | `{ nome: "Ana…", ficha: { anamnese: { alergias: "dipirona" } } }` |
| 3 | `$group` | `_id` = a chave do grupo (a alergia em minúsculas, para "Dipirona" e "dipirona" contarem juntas); `$sum: 1` soma 1 por documento | 2 → 2 | `{ _id: "dipirona", total_pacientes: 1 }` |
| 4 | `$sort` | mais comum primeiro; empate em ordem alfabética (`_id: 1`) | 2 → 2 | igual |
| 5 | `$limit` | só as 5 primeiras | 2 → 2 | igual |
| 6 | `$project` | renomeia `_id` para `alergia` e esconde o `_id` | 2 → 2 | `{ alergia: "dipirona", total_pacientes: 1 }` |

**Resultado:** `dipirona: 1` e `látex: 1`. Na demo, ao adicionar uma alergia a um paciente (`$addToSet`), o ranking muda na hora.

**Por que o `$unwind` é necessário?** O `$group` agrupa por um **valor**. Sem o `$unwind`, a chave seria o array inteiro (`["dipirona", "látex"]`), e cada combinação viraria um grupo diferente.

---

## 3. A2.2 — Relatório de documentos com contato do paciente

**Utilidade:** a recepção vê todos os termos com o status de assinatura, o telefone do paciente e quem emitiu, para cobrar os pendentes.

```js
app.pacientes.aggregate([
  { $match: { "documentos.0": { $exists: true } } },
  { $unwind: "$documentos" },
  { $lookup: { from: "usuarios", localField: "documentos.profissional_id", foreignField: "_id", as: "profissional" } },
  { $unwind: "$profissional" },
  { $sort: { "documentos.gerado_em": -1 } },
  { $project: {
      _id: 0,
      status_documento: "$documentos.status",
      documento: "$documentos.modelo.titulo",
      data_geracao: "$documentos.gerado_em",
      paciente_nome: "$nome",
      paciente_cpf: { $ifNull: ["$cpf", "não informado"] },
      paciente_telefone: { $ifNull: ["$contato.telefone", "não informado"] },
      profissional: "$profissional.nome",
      cro: { $concat: ["$profissional.cro.uf", " ", "$profissional.cro.numero"] },
  } },
])
```

| # | Estágio | Explicação | Entram → saem |
|---|---|---|---|
| 1 | `$match` | só pacientes com algum termo (Ana e Carlos) | 4 → 2 |
| 2 | `$unwind: "$documentos"` | cada termo embutido vira um item; **nome, CPF e telefone do paciente vêm junto**, sem buscar em lugar nenhum | 2 → 3 |
| 3 | `$lookup` | procura na coleção `usuarios` o documento cujo `_id` é igual a `documentos.profissional_id`; o resultado chega como array em `profissional` | 3 → 3 |
| 4 | `$unwind: "$profissional"` | o array tem 1 elemento; vira objeto para o `$project` ler `profissional.nome` | 3 → 3 |
| 5 | `$sort` | termos mais recentes primeiro | 3 → 3 |
| 6 | `$project` | monta as colunas do relatório; `$ifNull` mostra "não informado" quando falta CPF ou telefone; `$concat` junta "MG" + " " + "51234" | 3 → 3 |

**Resultado:**

| status | documento | paciente | telefone | profissional | CRO |
|---|---|---|---|---|---|
| enviado | Exodontia | Carlos Eduardo Ribeiro | (34) 98888-2222 | Dr. Lucas Ferreira | MG 51234 |
| assinado | Tratamento Endodôntico | Carlos Eduardo Ribeiro | (34) 98888-2222 | Dr. Lucas Ferreira | MG 51234 |
| assinado | Toxina Botulínica | Ana Beatriz Souza | (34) 99999-1111 | Dra. Mayra Oliveira | MG 45678 |

**Detalhe do `$lookup`:** `localField` é o campo **deste** documento, `foreignField` o campo na **outra** coleção, e `as` o nome do array onde o resultado é colocado.

---

## 4. Por que os dois pipelines são "bem diferentes"

| | A2.1 Top alergias | A2.2 Relatório de documentos |
|---|---|---|
| Objetivo | **reduzir** a uma estatística | **enriquecer** cada item |
| Coleções | uma (`pacientes`) | duas (`pacientes` + `usuarios`) |
| Array que o `$unwind` abre | de **valores simples** (textos) | de **subdocumentos** (termos) |
| Estágio-chave | `$group` + `$sum` | `$lookup` |
| Forma do resultado | muitos pacientes → até 5 grupos; o paciente original some | 1 termo → 1 linha; o termo continua existindo |
| Pergunta que responde | "o que é mais comum?" | "o que falta assinar e com quem falar?" |

Em uma frase: **o primeiro reduz documentos a números dentro de uma coleção; o segundo mantém cada item e o completa com dados de outra coleção.**

---

## 5. Perguntas prováveis

- **E se tirar o `$match` do começo?** O resultado é o mesmo (pacientes sem alergia não geram nada no `$unwind`), mas o MongoDB processa todos os documentos e não aproveita índice.
- **O `$unwind` apaga pacientes sem alergia?** Sim, por padrão ele descarta documentos com array vazio ou sem o campo. Com `preserveNullAndEmptyArrays: true` eles seriam mantidos.
- **Por que `$toLower`?** Para "Dipirona" e "dipirona" contarem como a mesma alergia.
- **Por que o profissional não está embutido no termo?** Ele é compartilhado por muitos pacientes e pode mudar (nome, CRO). Por isso o termo guarda só o `profissional_id`, e o `$lookup` busca o atual.
- **O `$lookup` é lento?** Ele usa o índice de `_id` da coleção `usuarios` (sempre existe), então cada busca é direta. Como roda depois do `$match` e do `$unwind`, só faz uma busca por termo.
- **Como rodar?** No shell do Compass ou `mongosh "<connection string>" --file scripts/03_consultas_exemplo.js`. As duas funcionalidades aparecem no final como `A2.1` e `A2.2`.
