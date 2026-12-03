-- ============================================================================
-- RutasVenezuela · Segunda entrega · Grupo 5 · NRC 17392
-- 04a_triggers_stephany.sql — Módulo A: FK entre módulos y restricciones explícitas
-- Autoría: Stephany Trias
-- Requiere: 01, 02 y 03 ya ejecutados (las 46 tablas existen).
-- ============================================================================

-- ---------------------------------------------------------------------------
-- PARTE 1 · FK hacia los módulos B y C (ALTER TABLE)
-- ---------------------------------------------------------------------------

-- RECORRIDO → VISITANTE (REALIZA, identificante). RESTRICT y no CASCADE: REQ-C-02 D,
-- un visitante con recorridos no se elimina (se conserva el historial de la ruta).
ALTER TABLE recorrido
    ADD CONSTRAINT fk_recorrido_visitante FOREIGN KEY (TipoDocumento, NumeroDocumento)
        REFERENCES visitante (TipoDocumento, NumeroDocumento) ON UPDATE CASCADE ON DELETE RESTRICT;

-- RECORRIDO → RUTA (SIGUE, (1,1)). RESTRICT: REQ-B-03 D, una ruta con recorridos no se borra.
ALTER TABLE recorrido
    ADD CONSTRAINT fk_recorrido_ruta FOREIGN KEY (EstadoRuta, MunicipioRuta, NombreRuta)
        REFERENCES ruta (NombreEstado, NombreMunicipio, NombreRuta) ON UPDATE CASCADE ON DELETE RESTRICT;

-- VISITA → VISITANTE (REGISTRA, identificante). RESTRICT por REQ-C-02 D.
ALTER TABLE visita
    ADD CONSTRAINT fk_visita_visitante FOREIGN KEY (TipoDocumento, NumeroDocumento)
        REFERENCES visitante (TipoDocumento, NumeroDocumento) ON UPDATE CASCADE ON DELETE RESTRICT;

-- EVALUACION → VISITANTE (EMITE, (1,1)). RESTRICT por REQ-C-02 D.
ALTER TABLE evaluacion
    ADD CONSTRAINT fk_evaluacion_visitante FOREIGN KEY (TipoDocumento, NumeroDocumento)
        REFERENCES visitante (TipoDocumento, NumeroDocumento) ON UPDATE CASCADE ON DELETE RESTRICT;

-- EVALUACION → RUTA (EVALÚA_RUTA, (0,1)). MATCH FULL: la FK compuesta va completa o vacía.
ALTER TABLE evaluacion
    ADD CONSTRAINT fk_evaluacion_ruta FOREIGN KEY (EstadoRuta, MunicipioRuta, NombreRuta)
        REFERENCES ruta (NombreEstado, NombreMunicipio, NombreRuta)
        MATCH FULL ON UPDATE CASCADE ON DELETE RESTRICT;

-- ---------------------------------------------------------------------------
-- PARTE 2 · Triggers y funciones del módulo A (RR-A-01 a RR-A-08)
-- Se completa en la Fase 4.
-- ---------------------------------------------------------------------------
