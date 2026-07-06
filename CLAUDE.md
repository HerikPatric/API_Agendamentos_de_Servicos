# CLAUDE.md — AgendaJá

Guia para o Claude Code trabalhar neste repositório. Leia antes de qualquer alteração.

## Visão geral

AgendaJá é uma **API REST back-end** (sem front-end) para agendamento de serviços
de prestadores de pequeno/médio porte (clínicas, barbearias, autônomos). Resolve dois
problemas: **overbooking** (dois clientes no mesmo horário/profissional) e **no-show**
(falta sem aviso). Três perfis de acesso: `ADMIN`, `PROFISSIONAL`, `CLIENTE`.

Priorize clareza, correção e cobertura de testes
sobre features extras. **Não adicione nada fora do escopo** (ver "Fora de escopo").

## Backlog de desenvolvimento

O backlog completo (fases, tarefas, dependências e citações a RF/RNF/CT) está em
`docs/backlog-desenvolvimento-agendaja.md` — **arquivo on-demand, não carregado
automaticamente**. Ao iniciar uma tarefa, leia a fase correspondente nesse arquivo
antes de codar, e implemente apenas a tarefa pedida. Não leia o backlog inteiro de
uma vez; carregue só a fase em foco para economizar contexto.

## Stack e versões

- Java 21 (LTS), Spring Boot 3.x, Maven
- Spring Web (REST), Spring Security + JWT (JJWT 0.12.6), Spring Data JPA/Hibernate
- PostgreSQL 16, Flyway (core + `flyway-database-postgresql`)
- Bean Validation (Jakarta), Spring Scheduler + JavaMail
- SpringDoc OpenAPI / Swagger UI
- JUnit 5 + Mockito, Testcontainers, JaCoCo (build falha se cobertura de serviço < 80%)
- Docker Compose, GitHub Actions

## Comandos

```bash
mvn clean verify          # build + testes + checagem de cobertura JaCoCo
mvn test                  # só testes
mvn spring-boot:run       # roda a app (precisa do Postgres via docker compose)
docker compose up -d      # sobe Postgres (e app, conforme o compose)
mvn jacoco:report         # gera relatório de cobertura em target/site/jacoco
```

Swagger UI: `/swagger-ui.html`.

## Estrutura de pacotes

Pacote base: `com.herik.agendaja` (ajuste se o real for diferente). Organize por camada:

```
com.herik.agendaja
├── controller      # REST controllers, recebem DTO, devolvem ResponseEntity
├── service         # regras de negócio, @Transactional aqui (não no controller)
├── repository      # interfaces Spring Data JPA
├── domain / model  # entidades JPA
├── dto             # request/response records; nunca expor entidade na borda
├── security        # JwtAuthenticationFilter, SecurityConfig, JwtService
├── exception       # GlobalExceptionHandler (@ControllerAdvice) + exceções custom
└── config          # OpenAPI, mail, scheduler, etc.
```

## Regras de arquitetura (inegociáveis)

- **Controller é fino**: só traduz HTTP → chamada de service e service → HTTP. Sem
  lógica de domínio, sem acesso a repositório direto.
- **Service tem a regra de negócio** e as transações (`@Transactional`).
- **Nunca exponha entidades JPA** em request/response. Use DTOs (records).
- **Repository** não contém lógica de negócio além de queries.
- Validação de entrada com Bean Validation (`@NotBlank`, `@Email`, `@Size`, `@Min`...)
  nos DTOs de request, sempre acompanhada de `@Valid` no controller.

## Regras de negócio críticas

### Prevenção de overbooking (LEIA COM ATENÇÃO)

`@Version` no `Agendamento` **NÃO previne overbooking** sozinho — overbooking são dois
INSERTs distintos, e lock otimista só protege updates da mesma linha. A garantia real é
uma **constraint de exclusão no PostgreSQL** (via `btree_gist`), criada em migration Flyway:

```sql
CREATE EXTENSION IF NOT EXISTS btree_gist;
ALTER TABLE agendamento ADD CONSTRAINT no_overbooking
  EXCLUDE USING gist (
    profissional_id WITH =,
    tsrange(data_hora_inicio, data_hora_fim) WITH &&
  ) WHERE (status = 'CONFIRMADO');
```

O `AgendamentoService` deve capturar a violação dessa constraint
(`DataIntegrityViolationException`) e devolver **HTTP 409** com "Horário já reservado".
Mantenha `@Version` no `Agendamento` apenas para corridas de *atualização*
(cancelar vs. marcar no-show simultâneos), tratando `OptimisticLockException` → 409.

### Autenticação e perfis

- API stateless: nenhuma sessão no servidor; estado vai no JWT.
- CSRF desabilitado (é API stateless).
- Senha sempre como hash BCrypt, nunca texto puro.
- JWT assinado com segredo via variável de ambiente; expiração configurável (padrão 8h).
- Autorização por perfil nos endpoints conforme RF01–RF17.

### Status e cadastro (decisões D1/D2)

- **Status do agendamento**: `CONFIRMADO`, `CANCELADO`, `NO_SHOW`.
- **NO_SHOW** é marcado por `PROFISSIONAL` ou `ADMIN` (não pelo cliente), apenas após
  o horário do agendamento ter passado.
- **Cadastro público** (`POST /auth/register`) cria somente `CLIENTE`. Criação de
  `PROFISSIONAL`/`ADMIN` é restrita a `ADMIN`.

## Persistência e migrations

- Todo schema vem de migrations Flyway versionadas (`V1__...`, `V2__...`).
- **NUNCA edite uma migration já aplicada/commitada** — crie uma nova.
- `ddl-auto` em `validate` (nunca `update`/`create` fora de teste).
- UUID como PK das entidades.

## Testes

- Cobertura ≥ 80% na camada de **service** (JaCoCo trava o build abaixo disso).
- Unitários (Mockito): isolar service de infra; cobrir caminho feliz e exceções.
- Integração (Testcontainers): Postgres real, com `reuse = true`.
- Caso obrigatório **CT02**: duas threads concorrentes no mesmo slot → exatamente um
  201, o outro 409. Esse teste valida a constraint de exclusão.

## Convenções de API REST

- Verbos: GET (ler), POST (criar), PUT/PATCH (atualizar), DELETE (remover).
- Status: 201 (criado), 204 (sem conteúdo), 400 (validação), 401 (não autenticado),
  403 (sem permissão), 404 (não encontrado), 409 (conflito).
- Recursos no plural, minúsculas, sem verbo na URI (`/agendamentos`, não `/criarAgendamento`).
- Erros sempre pelo `GlobalExceptionHandler`, JSON com `timestamp`, `status`, `error`, `message`.
  Nunca vazar stack trace ao cliente.

## Fluxo de Git

- Branches: `main` (estável), `develop` (integração), `feature/*`, `hotfix/*`.
- Trabalhe em `feature/<nome>` a partir de `develop`. PR para `develop`.
- Só faz merge com CI verde e cobertura na meta.

## O que NÃO fazer (fora de escopo)

- Front-end web ou app mobile
- Integração com pagamento (Stripe, PagSeguro...)
- WebSocket / tempo real
- Sincronização com Google Calendar / agendas externas
- Multi-tenancy
- Chat, avaliações, painel gráfico

Se uma tarefa pedir algo acima, pare e pergunte antes de implementar.