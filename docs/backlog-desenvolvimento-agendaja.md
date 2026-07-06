# Backlog de Desenvolvimento — AgendaJá

API REST de agendamento inteligente de serviços · Spring Boot 3.x / Java 21
Fonte de verdade: documentação no Notion (`API de Agendamento Inteligente de Serviços`).

> Formato de cada tarefa: **O quê** (objetivo) · **Depende de** · **Pronto quando** (definition of done) · citação ao RF/RNF/CT/EAP que a origina.
> `[x]` = concluída · `[ ]` = pendente · ⭐ = melhoria introduzida nesta revisão.

## 🤖 Como ler este arquivo (Claude Code)

Não leia o arquivo inteiro de uma vez fora de necessidade. Ao receber uma tarefa:

1. Identifique a fase em foco (ex.: "implemente a F6.3").
2. Leia **só essa fase** — cada item já é autocontido (objetivo, dependência, definition of done, RF/RNF/CT de origem).
3. Verifique a seção **"Decisões"** no changelog abaixo antes de implementar qualquer regra de status, cadastro ou overbooking — várias dúvidas (D1–D8) já foram resolvidas ali e têm prioridade sobre qualquer suposição.
4. Ao concluir uma tarefa, marque `[ ]` → `[x]` nesta mesma seção do arquivo.
5. Não pule a ordem de dependências (`Depende de`) sem confirmar com o usuário.

---

## 📋 Changelog desta revisão

Melhorias incorporadas após validação arquitetural:

1. ⭐ **Prevenção de overbooking via constraint de exclusão do PostgreSQL** (`btree_gist` + `EXCLUDE`). O `@Version` no `Agendamento` **não** previne overbooking sozinho (são dois INSERTs distintos, não um update concorrente). A garantia real passa a ser do banco. Resolve a dúvida **D8**. Ver F2.4 e F6.3.
2. ⭐ **`@Version` mantido só para corridas de atualização** (cancelar vs. marcar NO_SHOW), não como garantia de overbooking. Ver F3.5 e F6.4.
3. ⭐ **Índices de performance** em `agendamento` para a query de conflito (caminho mais quente). Ver F2.5.
4. ⭐ **Paginação** (`Pageable`) nos endpoints de listagem/histórico. Ver F7.5.
5. ⭐ **Envio de e-mail assíncrono** (`@Async`) para não impactar o tempo de resposta. Ver F10.3.
6. ⭐ **Pacote base padronizado** para `com.herik.agendaja`. Ver F1.3.

Decisões que estavam em aberto, agora resolvidas (confirme com o orientador se quiser):

- **D1 — quem marca NO_SHOW:** `PROFISSIONAL` ou `ADMIN`, via `PATCH /agendamentos/{id}/status`, somente após o horário do agendamento ter passado. Cliente não marca o próprio no-show. **Deixou de ser bloqueador.**
- **D2 — registro público vs. admin:** registro público (`POST /auth/register`) cria **apenas CLIENTE**; criação de `PROFISSIONAL`/`ADMIN` é restrita ao `ADMIN`. Reconcilia RF01 com EAP 3.4. **Deixou de ser bloqueador.**
- **D8 — reforço de constraint no banco:** resolvido pela constraint de exclusão (item 1 acima).

Decisões adotadas para destravar o desenvolvimento (defaults razoáveis):

- **D3 — cancelamento:** permitido enquanto `status = CONFIRMADO` e `dataHoraInicio` ainda no futuro.
- **D4 — fórmula de ocupação:** `(minutos agendados no período) / (minutos de disponibilidade no período) × 100`.
- **D5 — fuso horário:** persistir em UTC (`timestamptz`); expor/interpretar em `America/Sao_Paulo`.
- **D6 — 409 vs 422:** `400` para validação de formato/campos; `409` para conflito de estado (overbooking, fora de disponibilidade, e-mail já cadastrado). `422` não utilizado.
- **D7 — vínculo Usuario↔perfil:** registro público cria `Usuario(role=CLIENTE)` + `Cliente` vinculado (1:1); `ADMIN` cria `Usuario(role=PROFISSIONAL)` + `Profissional` (1:1).

---

## Fase 1 — Setup do projeto e ambiente

- [x] **1.1 Criar repositório e proteção de branch**
  O quê: repo no GitHub, `.gitignore` Java, branches `main`/`develop`, proteção de `main` (PR obrigatório).
  Pronto quando: `develop` publicada e `main` protegida. · EAP 2.1
- [x] **1.2 Auditar o `pom.xml`**
  O quê: dependências da stack corretas (Spring Web, Security, Data JPA, Validation, Mail; JJWT 0.12.6; Flyway core + `flyway-database-postgresql`; PostgreSQL driver; SpringDoc; Testcontainers; JaCoCo) e Java 21.
  Pronto quando: `mvn dependency:resolve` sem erro. · EAP 2.2
- [x] **1.3 ⭐ Padronizar pacote base e estrutura em camadas**
  O quê: pacote `com.herik.agendaja` com subpacotes `controller`, `service`, `repository`, `domain`, `dto`, `security`, `exception`, `config`.
  Depende de: 1.2 · Pronto quando: app sobe com a estrutura criada. · Seção 5.1
- [x] **1.4 Configurar `application.yml` com perfis dev/test/prod**
  O quê: datasource, `jpa.hibernate.ddl-auto=validate`, Flyway on, secrets via variável de ambiente (JWT, SMTP).
  Depende de: 1.3 · Pronto quando: perfis `dev`/`test` carregam sem segredo hardcoded. · RNF02, EAP 2.2
- [x] **1.5 Criar `Dockerfile` e `docker-compose.yml`**
  O quê: serviços `app` + `postgres:16`, variáveis de ambiente, volume de dados.
  Depende de: 1.4 · Pronto quando: `docker compose up` sobe app conectada ao Postgres. · RNF06, EAP 2.3
- [x] **1.6 Pipeline de CI no GitHub Actions**
  O quê: workflow que roda `mvn verify` a cada push/PR e publica relatório JaCoCo.
  Depende de: 1.5 · Pronto quando: primeiro build verde no push (**marco M1**). · EAP 2.5, RNF05

---

## Fase 2 — Banco de dados e migrations (Flyway)

- [x] **2.1 Ativar Flyway e validar execução automática**
  O quê: Flyway aplicando migrations na inicialização; `flyway_schema_history` criada.
  Depende de: 1.4 · Pronto quando: app inicia e registra `V1` aplicada. · RNF10, EAP 2.4
- [x] **2.2 `V1` — schema de `usuario`**
  O quê: tabela `usuario` (`id` UUID PK, `nome`, `email` UNIQUE, `password_hash`, `role`, `criado_em`).
  Depende de: 2.1 · Pronto quando: migration aplica e `email` é único. · RF01, OE01
- [x] **2.3 `V2` — schema de domínio**
  O quê: tabelas `profissional`, `cliente`, `servico`, `disponibilidade`, `agendamento`, `notificacao` com FKs e enums (`status`, `dia_semana`, `tipo`).
  Depende de: 2.2 · Pronto quando: todas as tabelas criadas com integridade referencial. · OE01, Seção 5.2
- [x] **2.4 ⭐ `V3` — constraint de exclusão anti-overbooking**
  O quê:
  ```sql
  CREATE EXTENSION IF NOT EXISTS btree_gist;
  ALTER TABLE agendamento ADD CONSTRAINT no_overbooking
    EXCLUDE USING gist (
      profissional_id WITH =,
      tsrange(data_hora_inicio, data_hora_fim) WITH &&
    ) WHERE (status = 'CONFIRMADO');
  ```
  Depende de: 2.3 · Pronto quando: dois INSERTs `CONFIRMADO` sobrepostos para o mesmo profissional são rejeitados pelo banco. · RF10, CT02, OE02 · **(resolve D8)**
- [x] **2.5 ⭐ `V4` — índices de performance**
  O quê: índice em `agendamento (profissional_id, data_hora_inicio)`; índice em `agendamento (cliente_id)` e `(status)`.
  Depende de: 2.3 · Pronto quando: `EXPLAIN` da consulta de conflito usa índice. · RNF01, RNF07

---

## Fase 3 — Modelagem (entidades JPA)

- [ ] **3.1 Entidade `Usuario` + enum `Role`**
  O quê: mapeamento JPA de `usuario`, enum `ADMIN/PROFISSIONAL/CLIENTE`.
  Depende de: 2.2 · Pronto quando: entidade mapeia a tabela sem `ddl-auto` divergir. · RF01
- [ ] **3.2 Entidades `Profissional` e `Cliente` (1:1 com `Usuario`)**
  Depende de: 3.1 · Pronto quando: relação 1:1 mapeada. · Seção 5.2 · (D7)
- [ ] **3.3 Entidades `Servico` e `Disponibilidade` (N:1 com `Profissional`)**
  Depende de: 3.2 · Pronto quando: relações N:1 mapeadas; enum `DiaSemana`. · RF05, RF07
- [ ] **3.4 Entidade `Agendamento`**
  O quê: FKs para profissional/cliente/serviço, `data_hora_inicio/fim`, enum `status` (CONFIRMADO/CANCELADO/NO_SHOW).
  Depende de: 3.3 · Pronto quando: entidade mapeada. · RF09, Seção 5.2
- [ ] **3.5 ⭐ Campo `@Version` em `Agendamento` (uso restrito a updates)**
  O quê: `@Version int version` para detectar corridas de **atualização** (cancelar vs. marcar NO_SHOW). Não é a garantia de overbooking (essa é a F2.4).
  Depende de: 3.4 · Pronto quando: update concorrente lança `OptimisticLockException`. · RF10 (esclarecido)
- [ ] **3.6 Entidade `Notificacao` (N:1 com `Agendamento`)**
  Depende de: 3.4 · Pronto quando: enum `TipoNotificacao` (CONFIRMACAO/LEMBRETE) mapeado. · RF12, RF13

---

## Fase 4 — Persistência (repositórios)

- [ ] **4.1 `UsuarioRepository`** com `findByEmail`. · RF02
- [ ] **4.2 Repositórios de `Profissional`, `Cliente`, `Servico`, `Disponibilidade`.** · EAP 4.1
- [ ] **4.3 `AgendamentoRepository`**
  O quê: query de conflito por profissional + intervalo; query de histórico com filtros; suporte a `Pageable`.
  Depende de: 4.2 · Pronto quando: métodos compilam e retornam dados esperados em teste. · RF08, RF16
- [ ] **4.4 `NotificacaoRepository`** para registro de envios. · RF12

---

## Fase 5 — DTOs e mapeamentos

- [ ] **5.1 DTOs de autenticação** (`RegisterRequest`, `LoginRequest`, `TokenResponse`). · RF01, RF02
- [ ] **5.2 DTOs de domínio** (request/response de profissional, serviço, cliente, disponibilidade). · EAP 4.2
- [ ] **5.3 DTOs de agendamento** (`AgendamentoRequest`, `AgendamentoResponse`, `SlotDisponivel`). · RF08, RF09
- [ ] **5.4 Regra: nunca expor entidade JPA na borda** — controllers só trafegam DTOs (records). · Seção 5.1

---

## Fase 6 — Serviços e regras de negócio

- [ ] **6.1 `DisponibilidadeService`**
  O quê: cálculo dos horários livres de um profissional/serviço numa data, considerando disponibilidade e agendamentos existentes.
  Depende de: 4.3 · Pronto quando: retorna slots corretos. · RF08
- [ ] **6.2 CRUDs de serviço** (`ProfissionalService`, `ServicoService`, `ClienteService`, `DisponibilidadeService` de cadastro) com `@Transactional`. · EAP 4.2
- [ ] **6.3 ⭐ `AgendamentoService` — criação com guarda anti-overbooking**
  O quê: validar disponibilidade → tentar persistir → **capturar `DataIntegrityViolationException` da constraint `no_overbooking`** → traduzir em conflito 409 "Horário já reservado".
  Depende de: 6.1, 2.4 · Pronto quando: criação simultânea resulta em exatamente um CONFIRMADO. · RF09, RF10, CT02, OE02
- [ ] **6.4 ⭐ `AgendamentoService` — cancelamento e NO_SHOW**
  O quê: cancelar (D3: só CONFIRMADO e futuro); marcar NO_SHOW (**D1:** só PROFISSIONAL/ADMIN, após o horário passar). Tratar `OptimisticLockException` (F3.5) como 409.
  Depende de: 6.3 · Pronto quando: transições de status respeitam as regras. · RF11, CT07 · **(resolve D1)**
- [ ] **6.5 `AuthService`** — registro (D2: público cria só CLIENTE) e autenticação com geração de JWT. · RF01, RF02 · **(resolve D2)**
- [ ] **6.6 `RelatorioService`** — taxa de ocupação (D4) e taxa de no-show por profissional/período. · RF14, RF15
- [ ] **6.7 `NotificacaoService`** — montar e registrar confirmação e lembrete (envio em F10). · RF12, RF13

---

## Fase 7 — API (controllers e endpoints REST)

- [ ] **7.1 `AuthController`** — `POST /auth/register` (público, CLIENTE), `POST /auth/login`. · RF01, RF02
- [ ] **7.2 CRUDs REST** — `ProfissionalController`, `ServicoController`, `ClienteController`, `DisponibilidadeController`. · RF04–RF07
- [ ] **7.3 `AgendamentoController` — criação e consulta de disponibilidade** (`POST /agendamentos`, `GET /agendamentos/disponibilidade`). · RF08, RF09
- [ ] **7.4 `AgendamentoController` — cancelamento e status** (`DELETE`/`PATCH /agendamentos/{id}/status`). · RF11 · (D1)
- [ ] **7.5 ⭐ `AgendamentoController` — histórico paginado** (`GET /agendamentos` com filtros + `Pageable`). · RF16
- [ ] **7.6 `RelatorioController`** — `GET /relatorios/ocupacao`, `GET /relatorios/no-show`. · RF14, RF15

---

## Fase 8 — Segurança (Spring Security + JWT)

- [ ] **8.1 `SecurityConfig`** — `SecurityFilterChain`, CSRF off (stateless), `BCryptPasswordEncoder`. · RNF02, EAP 3.2
- [ ] **8.2 `JwtService`** — geração, assinatura (segredo via env) e validação; expiração configurável (padrão 8h). · RNF02, EAP 3.3
- [ ] **8.3 `JwtAuthenticationFilter`** — valida token e popula o `SecurityContext`; ausência/expiração → 401. · RF03, CT03
- [ ] **8.4 Autorização por perfil** — regras por endpoint (`@PreAuthorize`/matchers) conforme RF01–RF17; acesso indevido → 403. · CT08
- [ ] **8.5 Endpoint admin de criação de PROFISSIONAL/ADMIN** (restrito a ADMIN). · RF01 · (D2)

---

## Fase 9 — Validações e tratamento global de erros

- [ ] **9.1 Bean Validation nos DTOs de request** (`@NotBlank`, `@Email`, `@Size`, `@Min`, `@Future`) + `@Valid` nos controllers. · RNF (qualidade), CT10
- [ ] **9.2 `GlobalExceptionHandler` (`@ControllerAdvice`)**
  O quê: corpo JSON padronizado (`timestamp`, `status`, `error`, `message`); mapeia validação→400, auth→401, autorização→403, não encontrado→404, conflito→409; genérico→500 sem stack trace.
  Depende de: 9.1 · Pronto quando: cada exceção retorna o status e corpo corretos. · Seção 4.9.1, CT03/CT08/CT09/CT10 · (D6)
- [ ] **9.3 E-mail duplicado no registro → 409** (`CT09`). · RF01, CT09

---

## Fase 10 — Notificações (e-mail + scheduler)

- [ ] **10.1 Configurar `JavaMailSender`** (SMTP via env; Gmail App Password no dev). · EAP 5.1, RNF (premissa)
- [ ] **10.2 Templates de e-mail** de confirmação e lembrete. · EAP 5.4
- [ ] **10.3 ⭐ Envio assíncrono de confirmação** (`@Async`) disparado após criação bem-sucedida; registra `Notificacao`. · RF12, CT05, RNF01
- [ ] **10.4 Job de lembretes com `@Scheduled`** — varre agendamentos CONFIRMADOS dentro da janela configurável (padrão 24h) e envia lembrete. · RF13, CT06, EAP 5.3

---

## Fase 11 — Testes (unitários e integração)

- [ ] **11.1 Unitários de serviço (JUnit 5 + Mockito)** — `AgendamentoService`, `AuthService`, `RelatorioService`, `NotificacaoService`; caminho feliz + exceções. · OE06, RNF05
- [ ] **11.2 Mock do `JavaMailSender`** — confirmação invocada 1×; `Notificacao` com `sucesso=true`. · CT05
- [ ] **11.3 Integração com Testcontainers (Postgres real, `reuse=true`)** — fluxos de auth e agendamento. · OE06, RNF05
- [ ] **11.4 ⭐ CT02 — teste de concorrência** — N threads no mesmo slot → exatamente um 201, demais 409 (valida a constraint F2.4). · CT02, R01
- [ ] **11.5 Demais cenários CT** — CT03, CT04, CT07, CT08, CT09, CT10. · Seção 4.9.3
- [ ] **11.6 JaCoCo ≥ 80% na camada de serviço** com regra de falha de build. · RNF05, OE06

---

## Fase 12 — Infra / DevOps

- [ ] **12.1 CI executando build + testes + JaCoCo** em todo push/PR (consolidar F1.6). · EAP 2.5
- [ ] **12.2 Gate de cobertura no PR** — merge bloqueado se < 80% no serviço. · Seção 4.9.1
- [ ] **12.3 (Opcional) Deploy de demonstração** em Railway/Render free tier. · Seção 4.8

---

## Fase 13 — Documentação

- [ ] **13.1 SpringDoc OpenAPI** — info do projeto, anotações nos controllers/DTOs; Swagger UI em `/swagger-ui.html`. · RF17, RNF09, EAP 6.2
- [ ] **13.2 Exemplos e códigos de status documentados** em todos os endpoints. · RNF09
- [ ] **13.3 `README.md`** — como subir com Docker Compose, rodar testes e acessar o Swagger. · RNF06
- [ ] **13.4 Conferência final** — todos os endpoints no Swagger, CI verde, cobertura ≥ 80% (**marco M4**). · Seção 4.9.4

---

## Marcos (do cronograma)

- **M1** — Infraestrutura operacional (Docker + CI verde + 1ª migration): fim da Fase 1–2.
- **M2** — Autenticação funcional (login/registro com JWT): fim da Fase 8.1–8.3.
- **M3** — API core completa (agendamento sem overbooking + e-mails): fim da Fase 10.
- **M4** — Entrega final (cobertura ≥ 80%, Swagger, apresentação): fim da Fase 13.

## Caminho crítico mínimo (se o prazo apertar)

F1 → F2 (com **2.4**) → F3 → F4 → F5 → F6.3/6.4 → F7.3/7.4 → F8.1–8.3 → F9.2 → F11.4 (CT02) → F13.1.
Notificações (F10), relatórios (F6.6/7.6) e cobertura completa entram depois — o que prova o conceito central é o **agendamento sem overbooking autenticado**, validado pelo CT02.
