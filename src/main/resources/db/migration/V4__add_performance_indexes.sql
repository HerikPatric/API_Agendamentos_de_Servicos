-- V4: Índices de performance para as queries mais frequentes em agendamento

-- Query crítica de conflito de horário (profissional + janela temporal)
CREATE INDEX idx_agendamento_profissional_inicio
    ON agendamento (profissional_id, data_hora_inicio);

-- Histórico por cliente
CREATE INDEX idx_agendamento_cliente
    ON agendamento (cliente_id);

-- Filtro por status (listagens, job de lembretes)
CREATE INDEX idx_agendamento_status
    ON agendamento (status);
