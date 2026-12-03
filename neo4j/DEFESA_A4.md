# Atividade A4 — Neo4j no Consentio (guia de defesa)

> **Requisito:** "criar um grafo que faça sentido para a aplicação, com pelo menos 2 tipos diferentes de vértices e 2 tipos diferentes de relacionamentos".
> **Entregue:** **9 tipos de vértice** e **14 tipos de relacionamento**, todos com direção, 34 vértices e 57 arestas com os mesmos dados de exemplo do MongoDB.
> **Arquivo:** [`01_criar_grafo_consentio.cypher`](01_criar_grafo_consentio.cypher) · **Visual:** aba **Grafo** de [`docs/index.html`](../docs/index.html)

## Ver o grafo

> 🔗 **Grafo interativo (arraste os vértices, clique nas consultas):** [tatareazz.github.io/consentio-nosql/#grafo](https://tatareazz.github.io/consentio-nosql/#grafo)

### Modelo: 9 tipos de vértice e 14 tipos de relacionamento

O GitHub desenha este diagrama a partir do código Mermaid. Cada caixa é um **rótulo** de vértice e cada seta é um **tipo de relacionamento**, com a direção usada no Cypher.

```mermaid
flowchart LR
    PROF[":Profissional<br/>(+ :Dentista)"]
    CLI[":Clinica"]
    PAC[":Paciente"]
    ALE[":Alergia"]
    PROC[":Procedimento"]
    MOD[":ModeloTermo"]
    DOC[":Documento"]
    CON[":Consulta"]
    LOT[":LoteProduto"]

    PROF -- "TRABALHA_EM" --> CLI
    PAC -- "PACIENTE_DE" --> CLI
    PAC -- "TEM_ALERGIA" --> ALE
    PROF -- "REALIZA" --> PROC
    PROC -- "USA_MODELO" --> MOD
    PROC -- "PODE_EXPOR_A" --> ALE
    PAC -- "AGENDOU" --> CON
    PROF -- "ATENDE" --> CON
    CON -- "PARA" --> PROC
    PROF -- "EMITIU" --> DOC
    PAC -- "RECEBEU_TERMO" --> DOC
    DOC -- "REFERENTE_A" --> PROC
    DOC -- "BASEADO_EM" --> MOD
    PAC -- "TRATADO_COM" --> LOT

    classDef paciente fill:#ccfbf1,stroke:#0d9488,color:#134e4a
    classDef prof fill:#ede9fe,stroke:#7c3aed,color:#3b0764
    classDef alergia fill:#fee2e2,stroke:#dc2626,color:#7f1d1d
    classDef proc fill:#dbeafe,stroke:#2563eb,color:#1e3a8a
    classDef outro fill:#f1f5f9,stroke:#64748b,color:#1e293b
    class PAC paciente
    class PROF prof
    class ALE alergia
    class PROC proc
    class CLI,MOD,DOC,CON,LOT outro
```

### Os dados: 34 vértices e 57 arestas

Captura da aba **Grafo** da demo, com os dados de exemplo (os mesmos do MongoDB):

![Grafo do Consentio com 34 vértices e 57 arestas](../docs/img/grafo-a4.png)

Cores: verde = `:Paciente` · roxo = `:Profissional:Dentista` (lilás claro = só `:Profissional`, a secretária) · cinza = `:Clinica` · vermelho = `:Alergia` · azul = `:Procedimento` · marrom = `:ModeloTermo` · laranja = `:Documento` · azul-petróleo = `:Consulta` · rosa = `:LoteProduto`.

### A consulta principal no grafo: alerta de alergia (Q2)

O caminho fecha um **ciclo** na Helena: ela agendou uma profilaxia, a profilaxia pode expor a látex, e ela tem alergia a látex. O Dr. Lucas, que atende a consulta, deve ser avisado.

```mermaid
flowchart LR
    H["Helena Costa Almeida<br/>:Paciente"]
    C["Consulta 04/11, 16h<br/>:Consulta (agendado)"]
    P["Profilaxia (limpeza)<br/>:Procedimento"]
    L["látex<br/>:Alergia"]
    D["Dr. Lucas Ferreira<br/>:Profissional:Dentista"]

    H -- "AGENDOU" --> C
    C -- "PARA" --> P
    P -- "PODE_EXPOR_A<br/>luvas e taça de borracha" --> L
    H -- "TEM_ALERGIA<br/>registrada na anamnese" --> L
    D -- "ATENDE" --> C

    classDef paciente fill:#ccfbf1,stroke:#0d9488,color:#134e4a
    classDef alerta fill:#fee2e2,stroke:#dc2626,color:#7f1d1d,stroke-width:3px
    classDef outro fill:#f1f5f9,stroke:#64748b,color:#1e293b
    class H paciente
    class L alerta
    class C,P,D outro
```

Na demo, o mesmo caminho aparece destacado no grafo completo:

![Consulta Q2 destacada no grafo](../docs/img/grafo-a4-alerta-alergia.png)

---

## 1. Por que um grafo faz sentido no Consentio

Os bancos NoSQL do projeto têm papéis diferentes:

| Banco | Tipo | O que guarda no Consentio | Pergunta típica |
|---|---|---|---|
| MongoDB | Documentos | O paciente com tudo o que é dele embutido (ficha, termos, agenda, odontograma, mapas) | "Me dê o prontuário da Ana" |
| Redis | Chave-valor em memória | Sessão de login, cache e contadores aproximados | "Esta sessão é válida?" e "Quantos usuários ativos hoje?" |
| **Neo4j** | **Grafo** | **As ligações entre pacientes, dentistas, procedimentos, alergias, termos e lotes** | **"Quem está ligado a quem, e por qual caminho?"** |

O grafo entra quando a pergunta **atravessa várias entidades**. No MongoDB isso viraria uma sequência de `$lookup`. No Neo4j é um caminho só, desenhado no próprio `MATCH`. Três perguntas reais do Consentio mostram isso:

1. **Alerta de alergia (Q2):** o paciente agendou uma consulta para um procedimento que pode expô-lo a algo de que ele é alérgico? O padrão é um **ciclo**: Paciente → Consulta → Procedimento → Alergia ← Paciente. Com os dados de exemplo, o grafo encontra a **Helena**: alergia a **látex**, agendada para **profilaxia** (luvas e taça de borracha) com o **Dr. Lucas**. É exatamente a observação "usar luvas nitrílicas" que já estava escrita à mão no agendamento dela no MongoDB. O grafo **descobre isso sozinho**.
2. **Recall de lote (Q4):** a Anvisa recolheu o lote C1234AB de toxina. Quem recebeu? No grafo, o nó do lote está a **um passo** de cada paciente que o recebeu.
3. **Impacto de revisar um termo (Q6):** o advogado vai mudar o modelo de Exodontia. Quais pacientes têm termos baseados na versão atual? Basta seguir as setas Modelo ← Documento ← Paciente.

**O que ficou fora do grafo, de propósito:** o odontograma, o texto completo dos termos e a anamnese inteira continuam embutidos no paciente no MongoDB. Esses dados pertencem a um único paciente e **não se ligam a outros**, então virar vértice não traria nenhuma pergunta nova. Só foi para o grafo o que **conecta** entidades. Por exemplo, a alergia vira um nó compartilhado e o lote do mapa facial vira um nó que liga vários pacientes.

---

## 2. Modelo do grafo

### Vértices (9 rótulos)

| Rótulo | Exemplos | Propriedade única | Por que é vértice |
|---|---|---|---|
| `:Clinica` | Sorriso Pleno, Consultório Dra. Paula | `id` | Agrupa profissionais e pacientes |
| `:Profissional` (+ `:Dentista`) | Dra. Mayra, Dr. Lucas, Júlia, Dra. Paula | `id` | Quem usa o sistema. Quem tem CRO ganha **dois rótulos** |
| `:Paciente` | Ana, Carlos, Helena, Pedro | `id` | Centro do sistema |
| `:Alergia` | dipirona, látex, penicilina | `nome` | **Um nó por alérgeno, compartilhado**: liga pacientes e procedimentos |
| `:Procedimento` | Exodontia, Canal, Toxina… | `codigo` | Catálogo comum a todos |
| `:ModeloTermo` | Termo de Exodontia v2… | `id` | Origem de cada documento |
| `:Documento` | os 3 termos gerados | `id` | Evento com 4 participantes (dentista, paciente, procedimento, modelo) |
| `:Consulta` | os 5 agendamentos | `id` | Evento com 3 participantes (paciente, dentista, procedimento) |
| `:LoteProduto` | C1234AB (Botox), AH98765 (ácido hialurônico) | `lote` | Rastreabilidade sanitária |

**Por que `Consulta` e `Documento` são vértices e não arestas?** Um relacionamento no Neo4j liga **exatamente dois** nós. Uma consulta envolve **três** (paciente, dentista e procedimento), e um termo envolve **quatro**. Quando um fato envolve mais de dois participantes, ele vira um nó intermediário, técnica chamada **reificação**. Assim cada participante se liga ao evento com sua própria seta.

### Relacionamentos (14 tipos)

| Relacionamento | Propriedades | Significado |
|---|---|---|
| `(Profissional)-[:TRABALHA_EM]->(Clinica)` | `papel` | vínculo e função na clínica |
| `(Paciente)-[:PACIENTE_DE]->(Clinica)` | `desde` | onde o paciente é atendido |
| `(Paciente)-[:TEM_ALERGIA]->(Alergia)` | `registrada_em`, `fonte` | vem de `ficha.anamnese.alergias` |
| `(Dentista)-[:REALIZA]->(Procedimento)` | — | especialidades |
| `(Procedimento)-[:USA_MODELO]->(ModeloTermo)` | — | qual termo cada procedimento exige |
| `(Procedimento)-[:PODE_EXPOR_A]->(Alergia)` | `contexto` | ex.: profilaxia → látex (luvas) |
| `(Paciente)-[:AGENDOU]->(Consulta)` | `criado_em` | quem marcou |
| `(Dentista)-[:ATENDE]->(Consulta)` | — | quem atende |
| `(Consulta)-[:PARA]->(Procedimento)` | — | o que será feito |
| `(Dentista)-[:EMITIU]->(Documento)` | `em` | quem gerou o termo |
| `(Paciente)-[:RECEBEU_TERMO]->(Documento)` | `status`, `assinado_em`, `metodo` | situação da assinatura |
| `(Documento)-[:REFERENTE_A]->(Procedimento)` | — | o termo é de qual procedimento |
| `(Documento)-[:BASEADO_EM]->(ModeloTermo)` | `versao` | versão do modelo usada |
| `(Paciente)-[:TRATADO_COM]->(LoteProduto)` | `data`, `regioes`, `quantidade`, `unidade` | aplicação registrada no mapa facial |

**Por que o `status` da assinatura fica na aresta `RECEBEU_TERMO` e não no `Documento`?** Porque ele descreve a **relação** entre o paciente e o termo (enviado a ele, assinado por ele). Propriedades em relacionamentos são um recurso próprio do modelo de grafo.

---

## 3. Explicação linha por linha do script

### 3.0 Cabeçalho
Comentários com `//` descrevem os 9 rótulos e os 14 relacionamentos. No Cypher, `//` é comentário de linha.

### 3.1 Restrições de unicidade
```cypher
CREATE CONSTRAINT paciente_id IF NOT EXISTS FOR (n:Paciente) REQUIRE n.id IS UNIQUE;
```
- `CREATE CONSTRAINT paciente_id`: cria uma regra chamada `paciente_id`.
- `IF NOT EXISTS`: não dá erro se o script rodar de novo.
- `FOR (n:Paciente) REQUIRE n.id IS UNIQUE`: não podem existir dois `:Paciente` com o mesmo `id`.
- A restrição também **cria um índice** nessa propriedade. O `MERGE` e o `MATCH ... {id: …}` usam esse índice para achar o nó direto, sem varrer o grafo inteiro.
- Há uma restrição por rótulo, na propriedade que identifica cada um: `id`, `codigo`, `nome` ou `lote`.

### 3.2 Limpeza
```cypher
MATCH (n)
WHERE n:Clinica OR n:Profissional OR ... OR n:LoteProduto
DETACH DELETE n;
```
- `MATCH (n)` percorre os nós, e o `WHERE n:Rotulo` filtra só os do Consentio. Assim nada de outro projeto no mesmo banco é apagado.
- `DETACH DELETE` apaga o nó **e as arestas ligadas a ele**. Um `DELETE` simples daria erro se o nó tivesse relacionamentos.
- Com isso o script pode ser executado várias vezes e sempre termina no mesmo estado.

### 3.3 Criação dos vértices
```cypher
MERGE (:Profissional:Dentista {id: "65c000000000000000000002", nome: "Dr. Lucas Ferreira", papel: "dentista", cro: "MG 51234"});
```
- `MERGE`: "encontre um nó igual a este; se não existir, crie". Rodar de novo não duplica.
  - `CREATE` sempre cria um nó novo e duplicaria a cada execução.
- `:Profissional:Dentista`: o nó tem **dois rótulos**. Toda consulta com `(:Profissional)` encontra o Dr. Lucas, e as consultas com `(:Dentista)` ignoram a secretária.
- `{ ... }`: propriedades do nó, em pares chave-valor.
- Os `id` são os **mesmos ObjectIds do MongoDB**. Isso permite cruzar os dois bancos: o `id` do nó Paciente é o `_id` do documento em `consentio.pacientes`.
- `date("1992-04-15")` e `datetime("2026-10-28T14:55:00Z")` gravam tipos de data de verdade, e não texto. Assim dá para comparar e ordenar.

### 3.4 Criação dos relacionamentos
```cypher
MATCH (p:Paciente {id: "65d000000000000000000003"}), (a:Alergia {nome: "látex"})
MERGE (p)-[:TEM_ALERGIA {registrada_em: date("2026-10-05"), fonte: "anamnese"}]->(a);
```
- `MATCH` acha as duas pontas pelo identificador único, usando o índice da restrição.
- `MERGE (p)-[:TEM_ALERGIA {...}]->(a)` cria a seta **de p para a** só se ela ainda não existir.
  - Os colchetes `[...]` são a aresta; `:TEM_ALERGIA` é o tipo; `{...}` são as propriedades da aresta; `->` é a direção.
- O parser da Neo4j mostra um **aviso** (não um erro) de "produto cartesiano" em `MATCH (p {...}), (a {...})`, porque são dois padrões sem ligação entre si. Aqui ele é inofensivo: cada lado encontra **exatamente um** nó pelo índice único, então o "produto" é 1 × 1 = 1 linha.

```cypher
MATCH (p:Profissional), (c:Clinica {id: "65b000000000000000000001"})
WHERE p.id IN ["65c…001", "65c…002", "65c…003"]
MERGE (p)-[:TRABALHA_EM {papel: p.papel}]->(c);
```
- `WHERE ... IN [lista]` liga vários profissionais de uma vez.
- `{papel: p.papel}` copia uma propriedade do nó para a aresta.

```cypher
MATCH (p:Paciente {id: …}), (c:Consulta {id: …}), (d:Dentista {id: …}), (pr:Procedimento {codigo: …})
MERGE (p)-[:AGENDOU {criado_em: …}]->(c) MERGE (d)-[:ATENDE]->(c) MERGE (c)-[:PARA]->(pr);
```
- Um único comando cria as três arestas da consulta reificada. Vários `MERGE` em sequência reaproveitam as variáveis do `MATCH`.

```cypher
MERGE (p)-[:TRATADO_COM {data: …, regioes: ["frontal", "glabela", …], quantidade: 46, unidade: "U"}]->(l);
```
- Propriedades podem ser **listas** (`regioes`). O Neo4j aceita listas de valores simples.

### 3.5 Consultas de exemplo

**Q1: prova do requisito**
```cypher
MATCH (n) RETURN labels(n) AS rotulos, count(*) AS total ORDER BY total DESC;
MATCH ()-[r]->() RETURN type(r) AS relacionamento, count(*) AS total ORDER BY total DESC;
```
- `labels(n)` devolve a lista de rótulos do nó. `type(r)` devolve o tipo da aresta. `count(*)` agrupa automaticamente pelas outras colunas do `RETURN`.
- `()-[r]->()` são nós anônimos: só interessa a aresta.
- Resultado: 9 rótulos e 14 tipos de relacionamento.

**Q2: alerta de alergia** (a consulta principal)
```cypher
MATCH (p:Paciente)-[:AGENDOU]->(c:Consulta)-[:PARA]->(pr:Procedimento)-[e:PODE_EXPOR_A]->(a:Alergia)<-[:TEM_ALERGIA]-(p),
      (d:Dentista)-[:ATENDE]->(c)
WHERE c.status IN ["agendado", "confirmado"]
RETURN p.nome AS paciente, a.nome AS alergia, pr.nome AS procedimento, e.contexto AS risco, c.inicio AS quando, d.nome AS avisar_dentista;
```
- A variável `p` aparece **no começo e no fim** do caminho, então o padrão só casa quando a alergia do procedimento é **a mesma** do paciente. Isso é um ciclo.
- A segunda parte, depois da vírgula, reaproveita `c` para achar o dentista que atende.
- `WHERE` mantém só consultas que ainda vão acontecer.
- `e.contexto` lê uma propriedade **da aresta**.
- Resultado: Helena · látex · Profilaxia · "luvas e taça de borracha" · 04/11 · Dr. Lucas.

**Q3: termos pendentes**
```cypher
MATCH (d:Dentista)-[:EMITIU]->(doc:Documento)<-[r:RECEBEU_TERMO]-(p:Paciente)
WHERE r.status <> "assinado" …
```
- Dois caminhos que convergem no mesmo documento (`->(doc)<-`).
- O filtro é feito na propriedade da aresta `r.status`.
- Resultado: termo de Exodontia do Carlos, "enviado", emitido pelo Dr. Lucas.

**Q4: recall de lote**: `(p:Paciente)-[t:TRATADO_COM]->(l:LoteProduto {lote: "C1234AB"})`. O filtro está dentro do padrão. Resultado: Ana, 46 U, com telefone.

**Q5: quem pode atender**
```cypher
MATCH (p:Paciente {nome: "Carlos Eduardo Ribeiro"})-[:PACIENTE_DE]->(cl:Clinica)<-[:TRABALHA_EM]-(d:Dentista)-[:REALIZA]->(pr:Procedimento {codigo: "END-001"})
```
- O caminho tem 3 saltos: paciente → clínica → dentista → procedimento. O rótulo `:Dentista` já exclui a secretária.
- Resultado: Dr. Lucas.

**Q6: impacto de revisar o modelo**: `(m:ModeloTermo {id: …})<-[b:BASEADO_EM]-(doc)<-[r:RECEBEU_TERMO]-(p)`. Segue as setas no sentido contrário (`<-`). Resultado: Carlos, versão 2, "enviado".

**Q7: vizinhança**: `(p:Paciente {nome: "Helena…"})-[r]-(x)`. Sem seta (`-[r]-`), ou seja, **qualquer direção** e **qualquer tipo**. `coalesce(x.nome, x.titulo, x.id)` mostra a primeira propriedade que existir. Resultado: clínica, alergia e consulta.

**Q8: carga por dentista**
```cypher
MATCH (d:Dentista)
OPTIONAL MATCH (d)-[:ATENDE]->(c:Consulta)
WITH d, count(DISTINCT c) AS consultas
OPTIONAL MATCH (d)-[:EMITIU]->(doc:Documento)
RETURN d.nome AS dentista, consultas, count(DISTINCT doc) AS termos_emitidos
```
- `OPTIONAL MATCH` funciona como um *left join*: mantém o dentista mesmo sem consultas. A Dra. Paula aparece com 0 termos.
- `WITH` fecha a primeira contagem antes da segunda, para que uma não multiplique a outra.
- `DISTINCT` evita contar o mesmo nó duas vezes.
- Resultado: Lucas 2/2, Mayra 2/1, Paula 1/0.

---

## 4. Como foi testado

- **Sintaxe:** o script passou no parser oficial da Neo4j (`@neo4j-cypher/language-support`) com **0 erros**. Os únicos avisos são os de produto cartesiano explicados acima.
- **Execução:** o script inteiro foi executado num motor openCypher (FalkorDB). Para esse teste, só as linhas de `CREATE CONSTRAINT` foram removidas e as datas viraram texto, porque esses dois pontos têm sintaxe própria do Neo4j. O resultado foi 34 vértices, 57 arestas e as 8 consultas com os resultados descritos acima.
- **Tela:** a aba **Grafo** da demo tem os mesmos 34 vértices e 57 arestas, e as consultas dão as mesmas linhas. Isso foi conferido automaticamente contra a execução do script.

---

## 5. Como executar

**Opção A: Neo4j Aura (nuvem, grátis)**
1. Crie uma instância **AuraDB Free** em https://neo4j.com/cloud/aura-free/ e guarde a senha.
2. Clique em **Open** → **Query**.
3. Cole o conteúdo de `neo4j/01_criar_grafo_consentio.cypher` e execute. O editor aceita vários comandos separados por `;`.
4. Para ver o grafo inteiro: `MATCH (n)-[r]->(m) RETURN n, r, m`.

**Opção B: Neo4j Desktop**: crie um banco local, abra o **Neo4j Browser**, cole o script e execute.

**Opção C: terminal**
```bash
cypher-shell -a neo4j+s://<host> -u neo4j -p <senha> -f neo4j/01_criar_grafo_consentio.cypher
```

---

## 6. Perguntas prováveis do professor

**"Por que não fazer tudo no MongoDB?"**
O MongoDB é ótimo para ler o paciente inteiro de uma vez. Já perguntas que **atravessam** entidades, como alergia × procedimento × consulta, viram vários `$lookup` encadeados, cada um varrendo uma coleção. No grafo, cada nó guarda ponteiros diretos para os vizinhos (*index-free adjacency*). Percorrer um caminho custa proporcional ao **caminho**, não ao tamanho do banco.

**"Os dados não ficam duplicados entre MongoDB e Neo4j?"**
Ficam só os identificadores e poucos atributos de exibição, como nome e status. O MongoDB é a fonte da verdade. O Neo4j é uma **projeção das relações**, atualizada quando um termo é emitido, uma consulta é marcada ou uma alergia é registrada (por exemplo, por um processo que lê as mudanças do MongoDB). É o padrão de **persistência poliglota**: cada banco faz o que faz melhor.

**"Por que `MERGE` e não `CREATE`?"**
`MERGE` é idempotente: rodar o script duas vezes não duplica nós nem arestas. Junto com as restrições de unicidade, garante um nó por `id`.

**"O que é um rótulo e por que dois no mesmo nó?"**
Rótulo é o "tipo" do vértice e pode haver vários. `:Profissional:Dentista` permite que consultas sobre todos os usuários usem `:Profissional` e que consultas clínicas usem `:Dentista`, sem duplicar o nó.

**"Por que relacionamentos têm direção?"**
No Neo4j toda aresta tem direção, mas a consulta pode ignorá-la usando `-[r]-`, como na Q7. A direção carrega significado: `(Dentista)-[:EMITIU]->(Documento)` é diferente de `(Paciente)-[:RECEBEU_TERMO]->(Documento)`.

**"Qual a diferença entre propriedade no nó e na aresta?"**
No nó fica o que é do objeto, como o nome do paciente ou o lote do produto. Na aresta fica o que é da **relação**: quando a alergia foi registrada, o status da assinatura, quantas unidades daquele lote o paciente recebeu.

**"O que acontece se o paciente tiver alergia nova?"**
Basta um `MERGE (p)-[:TEM_ALERGIA]->(a)`. A Q2 passa a alertar automaticamente todas as consultas dele que envolvam aquele alérgeno, sem mudar nenhuma consulta Cypher.

**"Por que `Alergia` é um nó e não uma lista dentro do paciente, como no MongoDB?"**
No grafo, o alérgeno precisa ser **compartilhado** para ligar pacientes e procedimentos. É essa ligação que torna possível o alerta da Q2. No MongoDB, a lista dentro do paciente serve para ler a ficha. No Neo4j, o nó serve para conectar.
