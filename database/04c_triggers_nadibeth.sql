-- ============================================================================
-- RutasVenezuela · Segunda entrega · Grupo 5 · NRC 17392
-- 04c_triggers_nadibeth.sql — Módulo C: FK entre módulos y restricciones explícitas
-- Autoría: Nadibeth Buiz
-- Requiere: 01, 02 y 03 ya ejecutados (las 46 tablas existen).
-- ============================================================================

-- ---------------------------------------------------------------------------
-- PARTE 1 · FK hacia los módulos A y B (ALTER TABLE)
-- ---------------------------------------------------------------------------

-- GUIA → MUNICIPIO (ASIGNADO_A, (1,1)). RESTRICT: REQ-A-02 D, un municipio con guías
-- asignados no se elimina.
ALTER TABLE guia
    ADD CONSTRAINT fk_guia_municipio FOREIGN KEY (EstadoZona, MunicipioZona)
        REFERENCES municipio (NombreEstado, NombreMunicipio) ON UPDATE CASCADE ON DELETE RESTRICT;

-- ADSCRITO_A → RUTA. RESTRICT: REQ-B-03 D, una ruta con guías adscritos no se borra.
ALTER TABLE adscrito_a
    ADD CONSTRAINT fk_adscrito_ruta FOREIGN KEY (EstadoRuta, MunicipioRuta, NombreRuta)
        REFERENCES ruta (NombreEstado, NombreMunicipio, NombreRuta) ON UPDATE CASCADE ON DELETE RESTRICT;

-- EXPERIENCIA → RUTA (TRANSCURRE_EN, (1,1)). RESTRICT: REQ-B-03 D.
ALTER TABLE experiencia
    ADD CONSTRAINT fk_experiencia_ruta FOREIGN KEY (EstadoRuta, MunicipioRuta, NombreRuta)
        REFERENCES ruta (NombreEstado, NombreMunicipio, NombreRuta) ON UPDATE CASCADE ON DELETE RESTRICT;

-- INCLUYE_HITO → HITO. RESTRICT: REQ-A-04 D, un hito incluido en experiencias no se borra.
ALTER TABLE incluye_hito
    ADD CONSTRAINT fk_incluyehito_hito FOREIGN KEY (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito)
        REFERENCES hito (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito)
        ON UPDATE CASCADE ON DELETE RESTRICT;

-- CREDENCIAL → HITO (DA_ACCESO, (0,1)). MATCH FULL: completa o vacía. RESTRICT: REQ-A-04 D.
ALTER TABLE credencial
    ADD CONSTRAINT fk_credencial_hito FOREIGN KEY (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito)
        REFERENCES hito (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito)
        MATCH FULL ON UPDATE CASCADE ON DELETE RESTRICT;

-- ---------------------------------------------------------------------------
-- PARTE 2 · Triggers, funciones y procedimientos del módulo C (RR-C-01 a RR-C-13)
-- Se completa en la Fase 4.
-- ---------------------------------------------------------------------------