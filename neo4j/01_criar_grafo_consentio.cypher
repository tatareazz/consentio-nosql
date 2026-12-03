// =====================================================================
// Consentio — Atividade A4: grafo no Neo4j
// =====================================================================
// Como executar (escolha uma opção):
//   - Neo4j Aura (grátis) ou Neo4j Desktop → abra o Query/Browser,
//     cole o arquivo inteiro e execute (o editor aceita vários comandos
//     separados por ";").
//   - Terminal:  cypher-shell -a neo4j+s://<host> -u neo4j -p <senha> -f neo4j/01_criar_grafo_consentio.cypher
//
// O grafo usa os MESMOS ids e nomes dos dados de exemplo do MongoDB
// (scripts/02_inserir_exemplos.js). O MongoDB continua sendo a fonte da
// verdade dos documentos; o Neo4j guarda as RELAÇÕES entre eles para
// responder perguntas de "quem está ligado a quem".
//
// VÉRTICES (9 rótulos)
//   (:Clinica)        clínica cliente do Consentio
//   (:Profissional)   quem usa o sistema; quem tem CRO ganha também o
//                     rótulo :Dentista  →  (:Profissional:Dentista)
//   (:Paciente)       paciente da clínica
//   (:Alergia)        alérgeno registrado na anamnese (dipirona, látex…)
//   (:Procedimento)   item do catálogo (exodontia, canal, toxina…)
//   (:ModeloTermo)    modelo do termo de consentimento (com versão)
//   (:Documento)      termo gerado para um paciente
//   (:Consulta)       agendamento (liga paciente + dentista + procedimento)
//   (:LoteProduto)    lote de produto aplicado (toxina, ácido hialurônico)
//
// RELACIONAMENTOS (14 tipos, todos com direção)
//   (Profissional)-[:TRABALHA_EM {papel}]->(Clinica)
//   (Paciente)-[:PACIENTE_DE {desde}]->(Clinica)
//   (Paciente)-[:TEM_ALERGIA {registrada_em, fonte}]->(Alergia)
//   (Dentista)-[:REALIZA]->(Procedimento)
//   (Procedimento)-[:USA_MODELO]->(ModeloTermo)
//   (Procedimento)-[:PODE_EXPOR_A {contexto}]->(Alergia)
//   (Paciente)-[:AGENDOU {criado_em}]->(Consulta)
//   (Dentista)-[:ATENDE]->(Consulta)
//   (Consulta)-[:PARA]->(Procedimento)
//   (Dentista)-[:EMITIU {em}]->(Documento)
//   (Paciente)-[:RECEBEU_TERMO {status, assinado_em, metodo}]->(Documento)
//   (Documento)-[:REFERENTE_A]->(Procedimento)
//   (Documento)-[:BASEADO_EM {versao}]->(ModeloTermo)
//   (Paciente)-[:TRATADO_COM {data, regioes, quantidade, unidade}]->(LoteProduto)
// =====================================================================


// ---------------------------------------------------------------------
// 0) Restrições de unicidade (também criam índice no id)
//    MERGE usa esse índice para achar o nó rápido e não duplicar.
// ---------------------------------------------------------------------
CREATE CONSTRAINT clinica_id IF NOT EXISTS FOR (n:Clinica) REQUIRE n.id IS UNIQUE;
CREATE CONSTRAINT profissional_id IF NOT EXISTS FOR (n:Profissional) REQUIRE n.id IS UNIQUE;
CREATE CONSTRAINT paciente_id IF NOT EXISTS FOR (n:Paciente) REQUIRE n.id IS UNIQUE;
CREATE CONSTRAINT alergia_nome IF NOT EXISTS FOR (n:Alergia) REQUIRE n.nome IS UNIQUE;
CREATE CONSTRAINT procedimento_codigo IF NOT EXISTS FOR (n:Procedimento) REQUIRE n.codigo IS UNIQUE;
CREATE CONSTRAINT modelo_id IF NOT EXISTS FOR (n:ModeloTermo) REQUIRE n.id IS UNIQUE;
CREATE CONSTRAINT documento_id IF NOT EXISTS FOR (n:Documento) REQUIRE n.id IS UNIQUE;
CREATE CONSTRAINT consulta_id IF NOT EXISTS FOR (n:Consulta) REQUIRE n.id IS UNIQUE;
CREATE CONSTRAINT lote_codigo IF NOT EXISTS FOR (n:LoteProduto) REQUIRE n.lote IS UNIQUE;


// ---------------------------------------------------------------------
// 1) Começa do zero: apaga SÓ os nós do Consentio (e suas relações)
// ---------------------------------------------------------------------
MATCH (n)
WHERE n:Clinica OR n:Profissional OR n:Paciente OR n:Alergia OR n:Procedimento
   OR n:ModeloTermo OR n:Documento OR n:Consulta OR n:LoteProduto
DETACH DELETE n;


// ---------------------------------------------------------------------
// 2) VÉRTICES
// ---------------------------------------------------------------------

// Clínicas
MERGE (:Clinica {id: "65b000000000000000000001", nome: "Clínica Sorriso Pleno", cidade: "Uberlândia", uf: "MG", plano: "Business"});
MERGE (:Clinica {id: "65b000000000000000000002", nome: "Consultório Dra. Paula Lima", cidade: "Uberlândia", uf: "MG", plano: "Básico"});

// Profissionais — quem tem CRO recebe também o rótulo :Dentista
MERGE (:Profissional:Dentista {id: "65c000000000000000000001", nome: "Dra. Mayra Oliveira", papel: "administrador", cro: "MG 45678"});
MERGE (:Profissional:Dentista {id: "65c000000000000000000002", nome: "Dr. Lucas Ferreira", papel: "dentista", cro: "MG 51234"});
MERGE (:Profissional {id: "65c000000000000000000003", nome: "Júlia Martins", papel: "secretaria"});
MERGE (:Profissional:Dentista {id: "65c000000000000000000004", nome: "Dra. Paula Lima", papel: "administrador", cro: "MG 60321"});

// Pacientes
MERGE (:Paciente {id: "65d000000000000000000001", nome: "Ana Beatriz Souza", cpf: "123.456.789-09", nascimento: date("1992-04-15"), telefone: "(34) 99999-1111"});
MERGE (:Paciente {id: "65d000000000000000000002", nome: "Carlos Eduardo Ribeiro", cpf: "987.654.321-00", nascimento: date("1978-11-02"), telefone: "(34) 98888-2222"});
MERGE (:Paciente {id: "65d000000000000000000003", nome: "Helena Costa Almeida", nascimento: date("2015-06-30"), telefone: "(34) 97777-3333", responsavel: "Fernanda Costa Almeida"});
MERGE (:Paciente {id: "65d000000000000000000004", nome: "Pedro Henrique Nunes", cpf: "555.666.777-88", nascimento: date("1999-01-21")});

// Alergias (alérgenos) — um nó por alérgeno, compartilhado por todos os pacientes
MERGE (:Alergia {nome: "dipirona", tipo: "medicamento"});
MERGE (:Alergia {nome: "látex", tipo: "material"});
MERGE (:Alergia {nome: "penicilina", tipo: "medicamento"});

// Procedimentos (catálogo)
MERGE (:Procedimento {codigo: "CIR-001", nome: "Exodontia simples", categoria: "cirurgia"});
MERGE (:Procedimento {codigo: "DEN-010", nome: "Clareamento dental de consultório", categoria: "dentistica"});
MERGE (:Procedimento {codigo: "HOF-001", nome: "Aplicação de toxina botulínica", categoria: "harmonizacao_orofacial"});
MERGE (:Procedimento {codigo: "HOF-002", nome: "Preenchimento labial com ácido hialurônico", categoria: "harmonizacao_orofacial"});
MERGE (:Procedimento {codigo: "END-001", nome: "Tratamento endodôntico (molar)", categoria: "endodontia"});
MERGE (:Procedimento {codigo: "CLI-001", nome: "Profilaxia (limpeza)", categoria: "clinica_geral"});

// Modelos de termo (com versão vigente)
MERGE (:ModeloTermo {id: "65e000000000000000000001", titulo: "Termo de Consentimento — Exodontia", versao: 2});
MERGE (:ModeloTermo {id: "65e000000000000000000002", titulo: "Termo de Consentimento — Clareamento Dental", versao: 1});
MERGE (:ModeloTermo {id: "65e000000000000000000003", titulo: "Termo de Consentimento — Toxina Botulínica", versao: 3});
MERGE (:ModeloTermo {id: "65e000000000000000000004", titulo: "Termo de Consentimento — Preenchimento com Ácido Hialurônico", versao: 1});
MERGE (:ModeloTermo {id: "65e000000000000000000005", titulo: "Termo de Consentimento — Tratamento Endodôntico", versao: 1});

// Documentos gerados (termos)
MERGE (:Documento {id: "660000000000000000000001", titulo: "Termo de Consentimento — Toxina Botulínica", gerado_em: datetime("2026-10-28T14:55:00Z"), hash_sha256: "62644f687e6ee0b0e0e3032738abac4d4d1d2513279c38b373750eb07113d8e7"});
MERGE (:Documento {id: "660000000000000000000002", titulo: "Termo de Consentimento — Tratamento Endodôntico", gerado_em: datetime("2026-10-30T11:40:00Z"), hash_sha256: "6825460ecd668106742a7c5563464a0a82891befa9b71e705f09d921291be413"});
MERGE (:Documento {id: "660000000000000000000003", titulo: "Termo de Consentimento — Exodontia", gerado_em: datetime("2026-11-03T12:15:00Z"), hash_sha256: "904060c09cde36416ea258dd1fba1adc11bc4861723c074dc604c75814e79b9d"});

// Consultas (agendamentos)
MERGE (:Consulta {id: "661000000000000000000001", inicio: datetime("2026-10-28T14:30:00Z"), fim: datetime("2026-10-28T15:30:00Z"), status: "realizado"});
MERGE (:Consulta {id: "661000000000000000000002", inicio: datetime("2026-11-12T14:30:00Z"), fim: datetime("2026-11-12T15:00:00Z"), status: "confirmado", observacoes: "Retorno de 15 dias para avaliação da toxina."});
MERGE (:Consulta {id: "661000000000000000000003", inicio: datetime("2026-11-05T13:00:00Z"), fim: datetime("2026-11-05T14:00:00Z"), status: "agendado"});
MERGE (:Consulta {id: "661000000000000000000004", inicio: datetime("2026-11-04T19:00:00Z"), fim: datetime("2026-11-04T19:40:00Z"), status: "agendado"});
MERGE (:Consulta {id: "661000000000000000000005", inicio: datetime("2026-11-06T12:00:00Z"), fim: datetime("2026-11-06T13:30:00Z"), status: "agendado"});

// Lotes de produto aplicados (mapas faciais)
MERGE (:LoteProduto {lote: "C1234AB", produto: "Botox 100U", tipo: "toxina", validade: date("2027-09-30")});
MERGE (:LoteProduto {lote: "AH98765", produto: "Ácido hialurônico 1 mL", tipo: "preenchimento", validade: date("2027-12-31")});


// ---------------------------------------------------------------------
// 3) RELACIONAMENTOS
//    Padrão: MATCH acha as duas pontas pelo id; MERGE cria a seta uma
//    única vez (rodar o script de novo não duplica nada).
// ---------------------------------------------------------------------

// Quem trabalha em qual clínica
MATCH (p:Profissional), (c:Clinica {id: "65b000000000000000000001"})
WHERE p.id IN ["65c000000000000000000001", "65c000000000000000000002", "65c000000000000000000003"]
MERGE (p)-[:TRABALHA_EM {papel: p.papel}]->(c);
MATCH (p:Profissional {id: "65c000000000000000000004"}), (c:Clinica {id: "65b000000000000000000002"})
MERGE (p)-[:TRABALHA_EM {papel: p.papel}]->(c);

// Paciente pertence à clínica
MATCH (p:Paciente {id: "65d000000000000000000001"}), (c:Clinica {id: "65b000000000000000000001"}) MERGE (p)-[:PACIENTE_DE {desde: date("2026-10-20")}]->(c);
MATCH (p:Paciente {id: "65d000000000000000000002"}), (c:Clinica {id: "65b000000000000000000001"}) MERGE (p)-[:PACIENTE_DE {desde: date("2026-09-12")}]->(c);
MATCH (p:Paciente {id: "65d000000000000000000003"}), (c:Clinica {id: "65b000000000000000000001"}) MERGE (p)-[:PACIENTE_DE {desde: date("2026-10-05")}]->(c);
MATCH (p:Paciente {id: "65d000000000000000000004"}), (c:Clinica {id: "65b000000000000000000002"}) MERGE (p)-[:PACIENTE_DE {desde: date("2026-10-26")}]->(c);

// Alergias da anamnese (ficha.anamnese.alergias no MongoDB)
MATCH (p:Paciente {id: "65d000000000000000000001"}), (a:Alergia {nome: "dipirona"}) MERGE (p)-[:TEM_ALERGIA {registrada_em: date("2026-10-20"), fonte: "anamnese"}]->(a);
MATCH (p:Paciente {id: "65d000000000000000000003"}), (a:Alergia {nome: "látex"}) MERGE (p)-[:TEM_ALERGIA {registrada_em: date("2026-10-05"), fonte: "anamnese"}]->(a);

// Que procedimentos cada dentista realiza (especialidades)
MATCH (d:Dentista {id: "65c000000000000000000001"}), (pr:Procedimento) WHERE pr.codigo IN ["HOF-001", "HOF-002", "CLI-001"] MERGE (d)-[:REALIZA]->(pr);
MATCH (d:Dentista {id: "65c000000000000000000002"}), (pr:Procedimento) WHERE pr.codigo IN ["CIR-001", "END-001", "CLI-001"] MERGE (d)-[:REALIZA]->(pr);
MATCH (d:Dentista {id: "65c000000000000000000004"}), (pr:Procedimento) WHERE pr.codigo IN ["DEN-010", "CLI-001"] MERGE (d)-[:REALIZA]->(pr);

// Cada procedimento usa um modelo de termo
MATCH (pr:Procedimento {codigo: "CIR-001"}), (m:ModeloTermo {id: "65e000000000000000000001"}) MERGE (pr)-[:USA_MODELO]->(m);
MATCH (pr:Procedimento {codigo: "DEN-010"}), (m:ModeloTermo {id: "65e000000000000000000002"}) MERGE (pr)-[:USA_MODELO]->(m);
MATCH (pr:Procedimento {codigo: "HOF-001"}), (m:ModeloTermo {id: "65e000000000000000000003"}) MERGE (pr)-[:USA_MODELO]->(m);
MATCH (pr:Procedimento {codigo: "HOF-002"}), (m:ModeloTermo {id: "65e000000000000000000004"}) MERGE (pr)-[:USA_MODELO]->(m);
MATCH (pr:Procedimento {codigo: "END-001"}), (m:ModeloTermo {id: "65e000000000000000000005"}) MERGE (pr)-[:USA_MODELO]->(m);

// Procedimentos que podem expor o paciente a um alérgeno
MATCH (pr:Procedimento {codigo: "CIR-001"}), (a:Alergia {nome: "dipirona"}) MERGE (pr)-[:PODE_EXPOR_A {contexto: "analgésico no pós-operatório"}]->(a);
MATCH (pr:Procedimento {codigo: "CIR-001"}), (a:Alergia {nome: "penicilina"}) MERGE (pr)-[:PODE_EXPOR_A {contexto: "antibiótico profilático"}]->(a);
MATCH (pr:Procedimento {codigo: "CLI-001"}), (a:Alergia {nome: "látex"}) MERGE (pr)-[:PODE_EXPOR_A {contexto: "luvas e taça de borracha"}]->(a);
MATCH (pr:Procedimento {codigo: "END-001"}), (a:Alergia {nome: "látex"}) MERGE (pr)-[:PODE_EXPOR_A {contexto: "dique de borracha (isolamento absoluto)"}]->(a);
MATCH (pr:Procedimento {codigo: "DEN-010"}), (a:Alergia {nome: "látex"}) MERGE (pr)-[:PODE_EXPOR_A {contexto: "dique de borracha (barreira gengival)"}]->(a);

// Consultas: paciente AGENDOU, dentista ATENDE, consulta é PARA um procedimento
MATCH (p:Paciente {id: "65d000000000000000000001"}), (c:Consulta {id: "661000000000000000000001"}), (d:Dentista {id: "65c000000000000000000001"}), (pr:Procedimento {codigo: "HOF-001"})
MERGE (p)-[:AGENDOU {criado_em: datetime("2026-10-20T13:05:00Z")}]->(c) MERGE (d)-[:ATENDE]->(c) MERGE (c)-[:PARA]->(pr);
MATCH (p:Paciente {id: "65d000000000000000000001"}), (c:Consulta {id: "661000000000000000000002"}), (d:Dentista {id: "65c000000000000000000001"}), (pr:Procedimento {codigo: "HOF-001"})
MERGE (p)-[:AGENDOU {criado_em: datetime("2026-10-28T15:20:00Z")}]->(c) MERGE (d)-[:ATENDE]->(c) MERGE (c)-[:PARA]->(pr);
MATCH (p:Paciente {id: "65d000000000000000000002"}), (c:Consulta {id: "661000000000000000000003"}), (d:Dentista {id: "65c000000000000000000002"}), (pr:Procedimento {codigo: "CIR-001"})
MERGE (p)-[:AGENDOU {criado_em: datetime("2026-11-03T12:20:00Z")}]->(c) MERGE (d)-[:ATENDE]->(c) MERGE (c)-[:PARA]->(pr);
MATCH (p:Paciente {id: "65d000000000000000000003"}), (c:Consulta {id: "661000000000000000000004"}), (d:Dentista {id: "65c000000000000000000002"}), (pr:Procedimento {codigo: "CLI-001"})
MERGE (p)-[:AGENDOU {criado_em: datetime("2026-10-05T14:10:00Z")}]->(c) MERGE (d)-[:ATENDE]->(c) MERGE (c)-[:PARA]->(pr);
MATCH (p:Paciente {id: "65d000000000000000000004"}), (c:Consulta {id: "661000000000000000000005"}), (d:Dentista {id: "65c000000000000000000004"}), (pr:Procedimento {codigo: "DEN-010"})
MERGE (p)-[:AGENDOU {criado_em: datetime("2026-10-26T10:05:00Z")}]->(c) MERGE (d)-[:ATENDE]->(c) MERGE (c)-[:PARA]->(pr);

// Documentos: quem EMITIU, quem RECEBEU_TERMO (status da assinatura),
// a que procedimento se refere e em que modelo/versão foi BASEADO
MATCH (d:Dentista {id: "65c000000000000000000001"}), (doc:Documento {id: "660000000000000000000001"}), (p:Paciente {id: "65d000000000000000000001"}),
      (pr:Procedimento {codigo: "HOF-001"}), (m:ModeloTermo {id: "65e000000000000000000003"})
MERGE (d)-[:EMITIU {em: datetime("2026-10-28T14:55:00Z")}]->(doc)
MERGE (p)-[:RECEBEU_TERMO {status: "assinado", assinado_em: datetime("2026-10-28T15:05:00Z"), metodo: "presencial_tablet"}]->(doc)
MERGE (doc)-[:REFERENTE_A]->(pr)
MERGE (doc)-[:BASEADO_EM {versao: 3}]->(m);
MATCH (d:Dentista {id: "65c000000000000000000002"}), (doc:Documento {id: "660000000000000000000002"}), (p:Paciente {id: "65d000000000000000000002"}),
      (pr:Procedimento {codigo: "END-001"}), (m:ModeloTermo {id: "65e000000000000000000005"})
MERGE (d)-[:EMITIU {em: datetime("2026-10-30T11:40:00Z")}]->(doc)
MERGE (p)-[:RECEBEU_TERMO {status: "assinado", assinado_em: datetime("2026-10-30T11:50:00Z"), metodo: "presencial_papel"}]->(doc)
MERGE (doc)-[:REFERENTE_A]->(pr)
MERGE (doc)-[:BASEADO_EM {versao: 1}]->(m);
MATCH (d:Dentista {id: "65c000000000000000000002"}), (doc:Documento {id: "660000000000000000000003"}), (p:Paciente {id: "65d000000000000000000002"}),
      (pr:Procedimento {codigo: "CIR-001"}), (m:ModeloTermo {id: "65e000000000000000000001"})
MERGE (d)-[:EMITIU {em: datetime("2026-11-03T12:15:00Z")}]->(doc)
MERGE (p)-[:RECEBEU_TERMO {status: "enviado"}]->(doc)
MERGE (doc)-[:REFERENTE_A]->(pr)
MERGE (doc)-[:BASEADO_EM {versao: 2}]->(m);

// Lotes aplicados (vem de pacientes.mapas_faciais[] no MongoDB)
MATCH (p:Paciente {id: "65d000000000000000000001"}), (l:LoteProduto {lote: "C1234AB"})
MERGE (p)-[:TRATADO_COM {data: datetime("2026-10-28T15:00:00Z"), regioes: ["frontal", "glabela", "orbicular direito", "orbicular esquerdo"], quantidade: 46, unidade: "U"}]->(l);
MATCH (p:Paciente {id: "65d000000000000000000001"}), (l:LoteProduto {lote: "AH98765"})
MERGE (p)-[:TRATADO_COM {data: datetime("2026-09-15T15:00:00Z"), regioes: ["lábio superior", "lábio inferior"], quantidade: 0.9, unidade: "mL"}]->(l);


// =====================================================================
// 4) CONSULTAS DE EXEMPLO
//    (as mesmas da aba "Grafo Neo4j" da demo visual docs/index.html)
// =====================================================================

// Q1. Prova do requisito: quantos vértices de cada tipo…
MATCH (n)
RETURN labels(n) AS rotulos, count(*) AS total
ORDER BY total DESC;

// … e quantos relacionamentos de cada tipo
MATCH ()-[r]->()
RETURN type(r) AS relacionamento, count(*) AS total
ORDER BY total DESC;

// Q2. ALERTA DE ALERGIA (a consulta que justifica o grafo):
//     paciente com consulta futura para um procedimento que pode expô-lo
//     a algo de que ele tem alergia. O padrão fecha um ciclo:
//     Paciente → Consulta → Procedimento → Alergia ← Paciente
MATCH (p:Paciente)-[:AGENDOU]->(c:Consulta)-[:PARA]->(pr:Procedimento)-[e:PODE_EXPOR_A]->(a:Alergia)<-[:TEM_ALERGIA]-(p),
      (d:Dentista)-[:ATENDE]->(c)
WHERE c.status IN ["agendado", "confirmado"]
RETURN p.nome AS paciente, a.nome AS alergia, pr.nome AS procedimento,
       e.contexto AS risco, c.inicio AS quando, d.nome AS avisar_dentista;

// Q3. Termos pendentes de assinatura, com quem emitiu e o telefone do paciente
MATCH (d:Dentista)-[:EMITIU]->(doc:Documento)<-[r:RECEBEU_TERMO]-(p:Paciente)
WHERE r.status <> "assinado"
RETURN doc.titulo AS documento, r.status AS status, p.nome AS paciente,
       p.telefone AS telefone, d.nome AS emitido_por
ORDER BY doc.gerado_em DESC;

// Q4. Rastreabilidade de lote (recall da Anvisa): quem recebeu o lote C1234AB?
MATCH (p:Paciente)-[t:TRATADO_COM]->(l:LoteProduto {lote: "C1234AB"})
RETURN l.produto AS produto, p.nome AS paciente, p.telefone AS telefone,
       t.data AS aplicado_em, t.quantidade AS quantidade, t.unidade AS unidade;

// Q5. Quem pode atender? Dentistas da MESMA clínica do paciente que
//     realizam o procedimento (aqui: tratamento de canal para o Carlos)
MATCH (p:Paciente {nome: "Carlos Eduardo Ribeiro"})-[:PACIENTE_DE]->(cl:Clinica)<-[:TRABALHA_EM]-(d:Dentista)-[:REALIZA]->(pr:Procedimento {codigo: "END-001"})
RETURN p.nome AS paciente, pr.nome AS procedimento, d.nome AS dentista, d.cro AS cro, cl.nome AS clinica;

// Q6. Impacto de revisar um modelo de termo: se o advogado mudar o modelo
//     de Exodontia, quais termos já emitidos usaram a versão atual?
MATCH (m:ModeloTermo {id: "65e000000000000000000001"})<-[b:BASEADO_EM]-(doc:Documento)<-[r:RECEBEU_TERMO]-(p:Paciente)
RETURN m.titulo AS modelo, b.versao AS versao_usada, p.nome AS paciente, r.status AS status;

// Q7. Vizinhança completa de um paciente (o "prontuário em grafo"):
//     tudo que está a 1 passo da Helena, com o tipo de cada ligação
MATCH (p:Paciente {nome: "Helena Costa Almeida"})-[r]-(x)
RETURN type(r) AS relacionamento, labels(x) AS tipo, coalesce(x.nome, x.titulo, x.id) AS vizinho;

// Q8. Carga de cada dentista: consultas atendidas e termos emitidos
MATCH (d:Dentista)
OPTIONAL MATCH (d)-[:ATENDE]->(c:Consulta)
WITH d, count(DISTINCT c) AS consultas
OPTIONAL MATCH (d)-[:EMITIU]->(doc:Documento)
RETURN d.nome AS dentista, consultas, count(DISTINCT doc) AS termos_emitidos
ORDER BY consultas DESC, dentista;
