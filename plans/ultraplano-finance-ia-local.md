# UltraPlano - PulseBoard Financeiro com IA Local e Automacao de Extratos

## 1) Objetivo de produto

Construir um app financeiro de nivel acima de apps simples de controle de despesas, com foco em:

- Importacao automatica de extratos colados (texto) com conciliacao inteligente.
- IA local embarcada para privacidade (sem enviar dados financeiros para nuvem).
- Chat de consultoria financeira pessoal com tool calling para executar acoes no proprio app.
- Dashboard inicial com resumo financeiro objetivo + insights acionaveis.

Inspiracao funcional: app simples de despesas da Play Store (id tk.andrekunde.minhasdespesas), mas evoluido para automacao e consultoria local.

## 2) Resumo da grande varredura

### 2.1 Base atual do projeto (confirmado no codigo)

- Arquitetura Flutter com Provider + SQLite (sqflite).
- Fluxo financeiro atual cobre transacao manual, historico, orcamento e dashboard.
- Sem modulo de extrato, sem chat, sem IA local, sem migracoes de schema.

Arquivos-chave avaliados:

- [lib/main.dart](lib/main.dart)
- [lib/app.dart](lib/app.dart)
- [lib/providers/finance_provider.dart](lib/providers/finance_provider.dart)
- [lib/providers/dashboard_provider.dart](lib/providers/dashboard_provider.dart)
- [lib/database/database_helper.dart](lib/database/database_helper.dart)
- [lib/database/transaction_dao.dart](lib/database/transaction_dao.dart)
- [lib/models/transaction.dart](lib/models/transaction.dart)
- [lib/screens/finance/finance_screen.dart](lib/screens/finance/finance_screen.dart)
- [lib/screens/home/home_screen.dart](lib/screens/home/home_screen.dart)
- [android/app/build.gradle.kts](android/app/build.gradle.kts)
- [android/app/src/main/AndroidManifest.xml](android/app/src/main/AndroidManifest.xml)

### 2.2 Referencia externa validada (Google AI Edge Gallery)

Repositorio analisado:

- https://github.com/google-ai-edge/gallery

Pontos tecnicos relevantes confirmados:

- Suporte oficial a familia Gemma 4.
- Runtime local via LiteRT/LiteRT-LM.
- Function calling via ferramentas com anotacoes @Tool e @ToolParam.
- Padrao pronto de fluxo action -> tool -> execucao no dispositivo (Mobile Actions).
- Projeto sob licenca Apache-2.0 (permite reutilizacao com atribuicao e manutencao dos avisos de licenca).

Arquivos externos-chave mapeados para extracao/adaptacao:

- README.md (visao de features e requisitos gerais)
- DEVELOPMENT.md (setup para build local)
- Function_Calling_Guide.md (passo a passo de function calling)
- Android/src/app/src/main/java/com/google/ai/edge/gallery/ui/llmchat/LlmChatModelHelper.kt
- Android/src/app/src/main/java/com/google/ai/edge/gallery/runtime/LlmModelHelper.kt
- Android/src/app/src/main/java/com/google/ai/edge/gallery/customtasks/mobileactions/Actions.kt
- Android/src/app/src/main/java/com/google/ai/edge/gallery/customtasks/mobileactions/MobileActionsTools.kt
- Android/src/app/src/main/java/com/google/ai/edge/gallery/customtasks/mobileactions/MobileActionsViewModel.kt
- Android/src/app/src/main/java/com/google/ai/edge/gallery/customtasks/mobileactions/MobileActionsTask.kt
- Android/src/app/src/main/java/com/google/ai/edge/gallery/customtasks/agentchat/AgentTools.kt

## 3) Escopo funcional alvo

### 3.1 MVP estendido (fase de produto 1)

- Cadastro manual de transacoes (ja existe, manter e melhorar UX).
- Importar extrato por colagem de texto em portugues BR.
- Parser hibrido (regras + IA local opcional para classificacao).
- Revisao e confirmacao antes de gravar no banco.
- Dashboard com KPI financeiro + resumo inteligente.
- Chat financeiro local com comandos de app via tool calling com confirmacao.

### 3.2 Fase 2 (expansao)

- OCR de PDF/imagem de extrato.
- Investimentos (carteira, posicoes, aporte, rendimento).
- Reconciliacao avancada com deduplicacao historica por hash semantico.
- Memoria financeira local para conselhos contextualizados.

### 3.3 Fase 3 (premium)

- Simulador de metas (curto, medio, longo prazo).
- Planejamento de cenarios (otimista/base/conservador).
- Rotina de fechamento mensal automatizado.

## 4) Arquitetura alvo

### 4.1 Camadas

- Presentation (Flutter UI): telas, sheets, fluxos de confirmacao.
- Application (Providers/UseCases): orquestracao de parser, chat e ferramentas.
- Domain: entidades financeiras, extrato, importacao, recomendacoes.
- Data: SQLite DAOs, repositorios, cache local de contexto do chat.
- Native AI Bridge (Android): canal Flutter <-> Kotlin para runtime local Gemma.

### 4.2 Principio de privacidade

- Default offline first.
- Dados financeiros apenas locais.
- Sem telemetria de conteudo sensivel.
- Logs sanitizados.
- Todo tool call critico com etapa de confirmacao do usuario.

## 5) Design tecnico detalhado por feature

### 5.1 Importacao de extrato por colagem

Novo fluxo UX:

1. Usuario abre Finance > Importar extrato.
2. Cola texto bruto (copiado do banco).
3. Sistema normaliza texto e detecta linhas candidatas.
4. Parser extrai data, descricao, valor, sinal (entrada/saida), saldo opcional.
5. Classificador sugere categoria e tipo (receita/despesa/transferencia).
6. Tela de revisao mostra confianca por item.
7. Usuario edita, aprova e confirma lote.
8. Sistema grava com deduplicacao e gera relatorio de importacao.

Estrutura tecnica proposta:

- StatementNormalizer: limpeza, unificacao de separadores, timezone, moeda.
- StatementLineParser: regex/heuristicas por padrao de banco.
- StatementAiClassifier: usa IA local quando confianca de regra < limite.
- StatementReconciliationService: detecta duplicados e conflitos.
- StatementImportUseCase: orquestrador fim a fim.

Estruturas novas de dados (conceito):

- statement_import_batches
- statement_import_items
- transaction_sources
- transaction_embeddings (fase 2, opcional)

### 5.2 Chat financeiro local com consultoria

Capacidades esperadas:

- Perguntas sobre gastos, receita, saldo e tendencia.
- Dicas de investimento com base no historico local.
- Acoes diretas no app por tool calling (com confirmacao):
  - addExpense
  - addIncome
  - setBudget
  - addInvestmentContribution
  - createFinancialGoal
  - classifyPendingImportItem

Padrao de seguranca de acao:

1. Modelo sugere tool call estruturado.
2. App valida schema e regras de negocio.
3. UI mostra preview da acao.
4. Usuario confirma.
5. App executa e retorna resultado para o chat.

### 5.3 Dashboard com resumo inteligente de entrada

Resumo exibido na Home ao abrir:

- Saldo atual.
- Receita e despesas do mes.
- Top 3 categorias de gasto.
- Alertas de orcamento.
- Insight curto do dia (gerado localmente).

Regra recomendada:

- KPIs numericos sempre deterministas (SQL/Provider).
- Texto de insight via IA local, alimentado por contexto estruturado.
- Se IA indisponivel, usar fallback deterministico legivel.

## 6) Extracao de codigo do Google AI Edge Gallery (compliance)

### 6.1 O que extrair/adaptar

- Interface de runtime e ciclo de vida do modelo:
  - initialize, runInference, stopResponse, cleanUp.
- Fluxo de function calling com tools anotadas.
- Padrao de acao tipada + executor com retorno estruturado.
- Estrategia de reset de conversa e reinit de sessao.

### 6.2 O que NAO copiar literalmente

- UI Compose completa do Gallery.
- Features nao relacionadas (Tiny Garden, etc).
- Qualquer branding ou recurso visual especifico do app deles.

### 6.3 Requisitos de licenca

- Manter cabecalhos de copyright quando houver reutilizacao substantiva.
- Incluir arquivo NOTICE/ATTRIBUTION no projeto.
- Referenciar Apache-2.0 no repositorio e na documentacao tecnica.

## 7) Integracao Flutter x Android para IA local

### 7.1 Estrategia

- Criar modulo Kotlin no app Android para runtime LiteRT-LM.
- Expor via MethodChannel/EventChannel para Flutter:
  - initModel(modelId, config)
  - sendMessage(sessionId, prompt, tools)
  - cancel(sessionId)
  - closeSession(sessionId)
  - executeToolResult(sessionId, toolResult)

### 7.2 Estados de sessao

- idle
- loading_model
- ready
- generating
- waiting_tool_confirmation
- error

### 7.3 Restricoes de dispositivo

- O app atual usa minSdk do Flutter; para aproximar do baseline do Gallery, recomendar minSdk 31 para o modulo de IA local.
- Caso deseje manter ampla compatibilidade, usar arquitetura dual:
  - Devices >= 31: IA local completa.
  - Devices < 31: modo sem IA local (somente parser por regra + dashboard deterministico).

## 8) Mudancas de schema e dados

### 8.1 Situacao atual

- Banco esta em versao 1 sem onUpgrade ativo.

### 8.2 Plano de migracao

Versao 2:

- Adicionar metadados de origem em transactions:
  - sourceType (manual/import/chat/tool)
  - sourceRef
  - confidenceScore
  - rawDescription

Versao 3:

- Criar tabelas de importacao:
  - statement_import_batches
  - statement_import_items

Versao 4:

- Tabelas de chat e auditoria:
  - chat_sessions
  - chat_messages
  - tool_call_audit

Versao 5 (investimentos):

- investments
- investment_positions
- investment_transactions

## 9) Backlog tecnico por fases (execucao real)

### Fase A - Fundacao de dados e importacao (1 a 2 semanas)

- Criar migracoes DB v2-v3.
- Criar entidades e DAOs de importacao.
- Implementar parser de extrato por regras BR.
- Criar tela de colagem + revisao de itens.
- Implementar deduplicacao por assinatura de transacao.
- Testes unitarios de parser e reconciliacao.

Entrega: importacao por texto funcionando com confirmacao humana.

### Fase B - IA local e chat base (2 a 4 semanas)

- Criar bridge Android-Kotlin para runtime local.
- Integrar inicializacao e inferencia local (sem cloud).
- Tela de chat no app com historico local.
- Inserir contexto financeiro estruturado no prompt.
- Implementar fallback sem IA local.

Entrega: chat local funcionando e respondendo com base nos dados do app.

### Fase C - Tool calling financeiro (2 a 3 semanas)

- Definir schemas de ferramentas financeiras.
- Implementar executor de tool calls com validacao.
- Adicionar tela de confirmacao de acao.
- Criar trilha de auditoria de tool calls.
- Fluxo completo: pedir no chat -> confirmar -> executar -> refletir no dashboard.

Entrega: consultor que sugere e executa acoes no app com seguranca.

### Fase D - Dashboard inteligente e investimentos (2 a 4 semanas)

- Criar bloco de resumo inteligente na Home.
- Regras de alerta financeiro e tendencias.
- Modelagem inicial de investimentos.
- Ferramentas de investimento no chat.

Entrega: entrada do app com resumo financeiro util + trilha inicial de investimentos.

### Fase E - Polimento e release (1 a 2 semanas)

- Hardening de performance e memoria.
- Testes de regressao e usabilidade.
- Politica de privacidade e termo de uso in-app.
- Beta fechado com telemetria anonima de falhas (sem conteudo financeiro).

## 10) Mapa de implementacao no seu codigo atual

### 10.1 Arquivos a alterar primeiro

- [lib/database/database_helper.dart](lib/database/database_helper.dart)
- [lib/database/transaction_dao.dart](lib/database/transaction_dao.dart)
- [lib/providers/finance_provider.dart](lib/providers/finance_provider.dart)
- [lib/providers/dashboard_provider.dart](lib/providers/dashboard_provider.dart)
- [lib/screens/finance/finance_screen.dart](lib/screens/finance/finance_screen.dart)
- [lib/screens/home/home_screen.dart](lib/screens/home/home_screen.dart)
- [android/app/build.gradle.kts](android/app/build.gradle.kts)
- [android/app/src/main/AndroidManifest.xml](android/app/src/main/AndroidManifest.xml)

### 10.2 Pastas novas recomendadas

- lib/features/statement_import/
- lib/features/ai_chat/
- lib/features/investments/
- lib/services/ai_local/
- lib/services/tool_calling/
- android/app/src/main/kotlin/.../ai/

## 11) Testes e validacao

### 11.1 Unitarios

- Parser de extrato com cenarios de bancos diferentes.
- Dedupe de transacoes e reconciliacao.
- Regras de classificacao de categoria.
- Validacao de schema de tool calls.

### 11.2 Integracao

- Importacao completa de lote (colar -> revisar -> salvar).
- Chat consultando dados locais.
- Tool call adicionando transacao e atualizando dashboard.

### 11.3 E2E

- Jornada de primeiro uso.
- Jornada de importacao mensal.
- Jornada de pergunta + acao no chat.

## 12) KPIs de sucesso

- Taxa de acerto de parser > 90% em extratos alvo.
- Tempo medio de revisao por lote < 2 min.
- Precisao de categorizacao apos ajuste do usuario > 85%.
- Latencia media de resposta local aceitavel para uso diario.
- Zero envio de dados financeiros para servicos externos por default.

## 13) Riscos e mitigacoes

Risco: consumo de memoria da IA local em aparelhos intermediarios.

- Mitigacao: modo lite, limite de contexto, fallback sem IA.

Risco: extratos heterogeneos entre bancos.

- Mitigacao: parser por estrategia plugavel + amostras por banco.

Risco: acao automatica indevida via tool call.

- Mitigacao: confirmacao obrigatoria + auditoria + rollback em lotes.

Risco: migracao de banco sem perda.

- Mitigacao: scripts de migracao com testes de regressao e backup local.

## 14) Plano de execucao imediato (proxima sprint)

Sprint 1 (inicio recomendado agora):

1. Implementar migracao DB v2-v3.
2. Criar entidades/tabelas de importacao.
3. Criar UI de colagem de extrato e preview.
4. Implementar parser por regras BR com testes.
5. Integrar gravacao em transactions com sourceType=import.

Criterio de pronto da sprint 1:

- Usuario cola extrato de texto, revisa itens, confirma e ve impacto no dashboard sem quebrar fluxo atual.

## 15) Decisoes que precisam ficar travadas antes da fase B

- Baseline de Android para IA local: minSdk 31 global ou modo dual.
- Lista inicial de bancos alvo para parser (top 3).
- Politica de confirmacao de tool call (sempre confirmar ou confirmar por tipo de risco).
- Modelo inicial para chat: Gemma 4 E2B (ou fallback leve para aparelhos com menos RAM).

---

Status atual: varredura tecnica concluida e ultraplano pronto para execucao faseada.
