-- V3: Constraint de exclusão anti-overbooking via btree_gist
-- Garante que dois agendamentos CONFIRMADOS do mesmo profissional não se sobreponham.
-- @Version no Agendamento cobre corridas de UPDATE (cancelar vs. NO_SHOW); esta constraint
-- cobre corridas de INSERT (dois clientes tentando o mesmo slot simultaneamente).

CREATE EXTENSION IF NOT EXISTS btree_gist;

ALTER TABLE agendamento
    ADD CONSTRAINT no_overbooking
        EXCLUDE USING gist (
            profissional_id WITH =,
            tsrange(data_hora_inicio, data_hora_fim) WITH &&
        ) WHERE (status = 'CONFIRMADO');
