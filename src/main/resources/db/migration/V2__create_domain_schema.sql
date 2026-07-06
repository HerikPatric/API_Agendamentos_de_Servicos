-- V2: Schema de domínio — profissional, cliente, servico, disponibilidade, agendamento, notificacao

-- Enums
CREATE TYPE dia_semana        AS ENUM ('SEGUNDA', 'TERCA', 'QUARTA', 'QUINTA', 'SEXTA', 'SABADO', 'DOMINGO');
CREATE TYPE status_agendamento AS ENUM ('CONFIRMADO', 'CANCELADO', 'NO_SHOW');
CREATE TYPE tipo_notificacao  AS ENUM ('CONFIRMACAO', 'LEMBRETE');

-- Perfil estendido do profissional (1:1 com usuario)
CREATE TABLE profissional (
    id           UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    usuario_id   UUID         NOT NULL,
    especialidade VARCHAR(255),
    telefone     VARCHAR(20),
    criado_em    TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_profissional_usuario FOREIGN KEY (usuario_id) REFERENCES usuario(id) ON DELETE CASCADE,
    CONSTRAINT uq_profissional_usuario UNIQUE (usuario_id)
);

-- Perfil estendido do cliente (1:1 com usuario)
CREATE TABLE cliente (
    id         UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    usuario_id UUID        NOT NULL,
    telefone   VARCHAR(20),
    criado_em  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_cliente_usuario FOREIGN KEY (usuario_id) REFERENCES usuario(id) ON DELETE CASCADE,
    CONSTRAINT uq_cliente_usuario UNIQUE (usuario_id)
);

-- Serviços oferecidos por um profissional
CREATE TABLE servico (
    id               UUID           PRIMARY KEY DEFAULT gen_random_uuid(),
    profissional_id  UUID           NOT NULL,
    nome             VARCHAR(150)   NOT NULL,
    descricao        TEXT,
    duracao_minutos  INT            NOT NULL CHECK (duracao_minutos > 0),
    preco            NUMERIC(10, 2) NOT NULL CHECK (preco >= 0),
    ativo            BOOLEAN        NOT NULL DEFAULT TRUE,
    criado_em        TIMESTAMPTZ    NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_servico_profissional FOREIGN KEY (profissional_id) REFERENCES profissional(id) ON DELETE CASCADE
);

-- Janelas de disponibilidade semanal de um profissional
CREATE TABLE disponibilidade (
    id              UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    profissional_id UUID        NOT NULL,
    dia_semana      dia_semana  NOT NULL,
    hora_inicio     TIME        NOT NULL,
    hora_fim        TIME        NOT NULL,
    CONSTRAINT fk_disponibilidade_profissional FOREIGN KEY (profissional_id) REFERENCES profissional(id) ON DELETE CASCADE,
    CONSTRAINT ck_disponibilidade_horario CHECK (hora_inicio < hora_fim)
);

-- Agendamentos
CREATE TABLE agendamento (
    id               UUID               PRIMARY KEY DEFAULT gen_random_uuid(),
    profissional_id  UUID               NOT NULL,
    cliente_id       UUID               NOT NULL,
    servico_id       UUID               NOT NULL,
    data_hora_inicio TIMESTAMPTZ        NOT NULL,
    data_hora_fim    TIMESTAMPTZ        NOT NULL,
    status           status_agendamento NOT NULL DEFAULT 'CONFIRMADO',
    version          INT                NOT NULL DEFAULT 0,
    criado_em        TIMESTAMPTZ        NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_agendamento_profissional FOREIGN KEY (profissional_id) REFERENCES profissional(id),
    CONSTRAINT fk_agendamento_cliente      FOREIGN KEY (cliente_id)      REFERENCES cliente(id),
    CONSTRAINT fk_agendamento_servico      FOREIGN KEY (servico_id)      REFERENCES servico(id),
    CONSTRAINT ck_agendamento_intervalo    CHECK (data_hora_inicio < data_hora_fim)
);

-- Registro de notificações enviadas
CREATE TABLE notificacao (
    id             UUID             PRIMARY KEY DEFAULT gen_random_uuid(),
    agendamento_id UUID             NOT NULL,
    tipo           tipo_notificacao NOT NULL,
    enviado_em     TIMESTAMPTZ,
    sucesso        BOOLEAN          NOT NULL DEFAULT FALSE,
    CONSTRAINT fk_notificacao_agendamento FOREIGN KEY (agendamento_id) REFERENCES agendamento(id) ON DELETE CASCADE
);
