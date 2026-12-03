-- ============================================================================
-- RutasVenezuela · Segunda entrega · Grupo 5 · NRC 17392
-- 02_modulo_b_aaron.sql — Módulo B: rutas, red vial, transporte e incidencias
-- Autoría: Aaron Rojas (relaciones B-01 a B-18 de la sección 8.5)

-- ============================================================================

-- B-01 RUTA — débil de MUNICIPIO (SE_ORIGINA_EN), identificada por nombre + municipio
-- y estado de origen (D-02). DuracionEstimada es derivada (RE-26): no se almacena.
CREATE TABLE ruta (
    NombreEstado       VARCHAR(80)  NOT NULL,
    NombreMunicipio    VARCHAR(80)  NOT NULL,
    NombreRuta         VARCHAR(120) NOT NULL,
    MejorHorarioInicio TIME         NOT NULL,
    NivelDificultad    VARCHAR(15)  NOT NULL
        CONSTRAINT ruta_niveldificultad_check CHECK (NivelDificultad IN ('baja', 'media', 'alta')), -- RD-17
    CONSTRAINT ruta_pkey PRIMARY KEY (NombreEstado, NombreMunicipio, NombreRuta)
);
COMMENT ON TABLE ruta IS 'B-01 · Ruta turística (superclase) · Autoría: Aaron Rojas';

-- B-02 RUTA_FIJA — subclase de RUTA (opción 1 de traducción de especializaciones).
CREATE TABLE ruta_fija (
    NombreEstado    VARCHAR(80)  NOT NULL,
    NombreMunicipio VARCHAR(80)  NOT NULL,
    NombreRuta      VARCHAR(120) NOT NULL,
    ExpertoCurador  VARCHAR(120) NOT NULL,
    CONSTRAINT ruta_fija_pkey PRIMARY KEY (NombreEstado, NombreMunicipio, NombreRuta),
    CONSTRAINT fk_rutafija_ruta FOREIGN KEY (NombreEstado, NombreMunicipio, NombreRuta)
        REFERENCES ruta (NombreEstado, NombreMunicipio, NombreRuta) ON UPDATE CASCADE ON DELETE CASCADE
);
COMMENT ON TABLE ruta_fija IS 'B-02 · Subclase RUTA_FIJA · Autoría: Aaron Rojas';

-- B-03 RUTA_DINAMICA — subclase de RUTA; CREA → VISITANTE (1,1) va en 04b.
CREATE TABLE ruta_dinamica (
    NombreEstado    VARCHAR(80)  NOT NULL,
    NombreMunicipio VARCHAR(80)  NOT NULL,
    NombreRuta      VARCHAR(120) NOT NULL,
    TipoDocumento   VARCHAR(20)  NOT NULL,
    NumeroDocumento VARCHAR(30)  NOT NULL,
    CONSTRAINT ruta_dinamica_pkey PRIMARY KEY (NombreEstado, NombreMunicipio, NombreRuta),
    CONSTRAINT fk_rutadinamica_ruta FOREIGN KEY (NombreEstado, NombreMunicipio, NombreRuta)
        REFERENCES ruta (NombreEstado, NombreMunicipio, NombreRuta) ON UPDATE CASCADE ON DELETE CASCADE
);
COMMENT ON TABLE ruta_dinamica IS 'B-03 · Subclase RUTA_DINAMICA · Autoría: Aaron Rojas';

-- B-04 RUTA_DINAMICA_PREFERENCIA — multivaluado PreferenciasTransporte.
CREATE TABLE ruta_dinamica_preferencia (
    NombreEstado          VARCHAR(80)  NOT NULL,
    NombreMunicipio       VARCHAR(80)  NOT NULL,
    NombreRuta            VARCHAR(120) NOT NULL,
    PreferenciaTransporte VARCHAR(30)  NOT NULL
        CONSTRAINT ruta_dinamica_preferencia_preferenciatransporte_check CHECK (PreferenciaTransporte IN
        ('a pie', 'bicicleta', 'transporte público', 'vehículo adaptado')),                         -- RD-20
    CONSTRAINT ruta_dinamica_preferencia_pkey PRIMARY KEY
        (NombreEstado, NombreMunicipio, NombreRuta, PreferenciaTransporte),
    CONSTRAINT fk_preferencia_rutadinamica FOREIGN KEY (NombreEstado, NombreMunicipio, NombreRuta)
        REFERENCES ruta_dinamica (NombreEstado, NombreMunicipio, NombreRuta) ON UPDATE CASCADE ON DELETE CASCADE
);
COMMENT ON TABLE ruta_dinamica_preferencia IS 'B-04 · Multivaluado PreferenciasTransporte · Autoría: Aaron Rojas';

-- B-05 CLASIFICA_RUTA — M:N RUTA (1,N) – CATEGORÍA (0,N). La FK a CATEGORIA va en 04b.
CREATE TABLE clasifica_ruta (
    EstadoRuta      VARCHAR(80)  NOT NULL,
    MunicipioRuta   VARCHAR(80)  NOT NULL,
    NombreRuta      VARCHAR(120) NOT NULL,
    NombreCategoria VARCHAR(60)  NOT NULL,
    CONSTRAINT clasifica_ruta_pkey PRIMARY KEY (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria),
    CONSTRAINT fk_clasificaruta_ruta FOREIGN KEY (EstadoRuta, MunicipioRuta, NombreRuta)
        REFERENCES ruta (NombreEstado, NombreMunicipio, NombreRuta) ON UPDATE CASCADE ON DELETE CASCADE
);
COMMENT ON TABLE clasifica_ruta IS 'B-05 · M:N CLASIFICA_RUTA · Autoría: Aaron Rojas';

-- B-07 VIA — entidad fuerte con código (S-06).
CREATE TABLE via (
    CodigoVia VARCHAR(20)  NOT NULL,
    Nombre    VARCHAR(120) NOT NULL,
    Tipo      VARCHAR(30)  NOT NULL
        CONSTRAINT via_tipo_check CHECK (Tipo IN
        ('calle', 'avenida', 'bulevar', 'caminería', 'sendero', 'puente')),                       -- RD-18
    CONSTRAINT via_pkey PRIMARY KEY (CodigoVia)
);
COMMENT ON TABLE via IS 'B-07 · Vía de la red vial · Autoría: Aaron Rojas';

-- B-11 NODO_VIAL — punto de conexión explícito entre tramos (D-04).
CREATE TABLE nodo_vial (
    CodigoNodo VARCHAR(20)  NOT NULL,
    Latitud    NUMERIC(9,6) NOT NULL CONSTRAINT nodo_vial_latitud_check  CHECK (Latitud  BETWEEN -90  AND 90),
    Longitud   NUMERIC(9,6) NOT NULL CONSTRAINT nodo_vial_longitud_check CHECK (Longitud BETWEEN -180 AND 180),
    Elevacion  NUMERIC(8,2) NOT NULL CONSTRAINT nodo_vial_elevacion_check CHECK (Elevacion >= 0),
    CONSTRAINT nodo_vial_pkey PRIMARY KEY (CodigoNodo)
);
COMMENT ON TABLE nodo_vial IS 'B-11 · Nodo vial tridimensional · Autoría: Aaron Rojas';

-- B-08 TRAMO — débil de VIA; INICIA_EN y TERMINA_EN como FK renombradas (Tabla 8.2).
-- Desnivel es derivado (RE-27): no se almacena.
CREATE TABLE tramo (
    CodigoVia        VARCHAR(20)   NOT NULL,
    NumeroTramo      INTEGER       NOT NULL CONSTRAINT tramo_numerotramo_check CHECK (NumeroTramo >= 1),
    Longitud         NUMERIC(10,2) NOT NULL CONSTRAINT tramo_longitud_check CHECK (Longitud > 0),     -- RD-05
    EstadoOperativo  VARCHAR(25)   NOT NULL
        CONSTRAINT tramo_estadooperativo_check CHECK (EstadoOperativo IN
        ('habilitado', 'cierre parcial', 'cierre total')),                                          -- RD-13
    Trazado          VARCHAR(25)   NOT NULL
        CONSTRAINT tramo_trazado_check CHECK (Trazado IN ('a nivel', 'rampa', 'escalinata', 'elevado')), -- RD-18
    CondicionTerreno VARCHAR(60)   NOT NULL,
    CodigoNodoInicio VARCHAR(20)   NOT NULL,
    CodigoNodoFin    VARCHAR(20)   NOT NULL,
    CONSTRAINT tramo_pkey PRIMARY KEY (CodigoVia, NumeroTramo),
    CONSTRAINT chk_tramo_nodos_distintos CHECK (CodigoNodoInicio <> CodigoNodoFin),               -- RR-B-06
    CONSTRAINT fk_tramo_via FOREIGN KEY (CodigoVia)
        REFERENCES via (CodigoVia) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_tramo_nodoinicio FOREIGN KEY (CodigoNodoInicio)
        REFERENCES nodo_vial (CodigoNodo) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_tramo_nodofin FOREIGN KEY (CodigoNodoFin)
        REFERENCES nodo_vial (CodigoNodo) ON UPDATE CASCADE ON DELETE RESTRICT
);
COMMENT ON TABLE tramo IS 'B-08 · Tramo de vía entre dos nodos · Autoría: Aaron Rojas';

-- B-09 TRAMO_MODO_PERMITIDO — multivaluado ModosPermitidos.
CREATE TABLE tramo_modo_permitido (
    CodigoVia     VARCHAR(20) NOT NULL,
    NumeroTramo   INTEGER     NOT NULL,
    ModoPermitido VARCHAR(30) NOT NULL
        CONSTRAINT tramo_modo_permitido_modopermitido_check CHECK (ModoPermitido IN
        ('a pie', 'bicicleta', 'transporte público', 'vehículo adaptado')),                         -- RD-20
    CONSTRAINT tramo_modo_permitido_pkey PRIMARY KEY (CodigoVia, NumeroTramo, ModoPermitido),
    CONSTRAINT fk_modopermitido_tramo FOREIGN KEY (CodigoVia, NumeroTramo)
        REFERENCES tramo (CodigoVia, NumeroTramo) ON UPDATE CASCADE ON DELETE CASCADE
);
COMMENT ON TABLE tramo_modo_permitido IS 'B-09 · Multivaluado ModosPermitidos · Autoría: Aaron Rojas';

-- B-12 PARADA — entidad fuerte; Ubicación, Horario y Equipamiento se planarizan.
-- DisponibleTransbordo es derivado (RE-24): se calcula en una vista.
CREATE TABLE parada (
    CodigoParada       VARCHAR(20)   NOT NULL,
    Nombre             VARCHAR(120)  NOT NULL,
    Modalidad          VARCHAR(30)   NOT NULL
        CONSTRAINT parada_modalidad_check CHECK (Modalidad IN
        ('metro', 'autobús', 'embarcadero lacustre', 'embarcadero costero', 'teleférico')),       -- RD-19
    TarifaBasica       NUMERIC(10,2) NOT NULL CONSTRAINT parada_tarifabasica_check CHECK (TarifaBasica >= 0), -- RD-09
    NivelAccesibilidad VARCHAR(20)   NOT NULL
        CONSTRAINT parada_nivelaccesibilidad_check CHECK (NivelAccesibilidad IN ('alta', 'media', 'baja')),
    EstadoOperativo    VARCHAR(30)   NOT NULL
        CONSTRAINT parada_estadooperativo_check CHECK (EstadoOperativo IN
        ('activa', 'en mantenimiento', 'fuera de servicio')),                                       -- RD-12
    FrecuenciaPromedio INTEGER       NOT NULL CONSTRAINT parada_frecuenciapromedio_check CHECK (FrecuenciaPromedio > 0), -- RD-10
    AforoMaximo        INTEGER       NOT NULL CONSTRAINT parada_aforomaximo_check CHECK (AforoMaximo > 0),              -- RD-10
    Latitud            NUMERIC(9,6)  NOT NULL CONSTRAINT parada_latitud_check  CHECK (Latitud  BETWEEN -90  AND 90),
    Longitud           NUMERIC(9,6)  NOT NULL CONSTRAINT parada_longitud_check CHECK (Longitud BETWEEN -180 AND 180),
    Elevacion          NUMERIC(8,2)  NOT NULL CONSTRAINT parada_elevacion_check CHECK (Elevacion >= 0),
    HoraApertura       TIME          NOT NULL,
    HoraCierre         TIME          NOT NULL,
    Techo              BOOLEAN       NOT NULL DEFAULT FALSE,                                     -- RD-24
    Iluminacion        BOOLEAN       NOT NULL DEFAULT FALSE,
    Taquilla           BOOLEAN       NOT NULL DEFAULT FALSE,
    Vigilancia         BOOLEAN       NOT NULL DEFAULT FALSE,
    Estacionamiento    BOOLEAN       NOT NULL DEFAULT FALSE,
    Bicicletero        BOOLEAN       NOT NULL DEFAULT FALSE,
    CONSTRAINT parada_pkey PRIMARY KEY (CodigoParada),
    CONSTRAINT chk_parada_horario CHECK (HoraApertura < HoraCierre)                              -- RR-B-15
);
COMMENT ON TABLE parada IS 'B-12 · Parada de transporte y punto de transbordo · Autoría: Aaron Rojas';

-- B-06 ETAPA — débil de RUTA (COMPUESTA_POR); EN_HITO y EN_PARADA son (0,1).
-- La FK a HITO va en 04b.
CREATE TABLE etapa (
    NombreEstado      VARCHAR(80)  NOT NULL,
    NombreMunicipio   VARCHAR(80)  NOT NULL,
    NombreRuta        VARCHAR(120) NOT NULL,
    NumeroOrden       INTEGER      NOT NULL CONSTRAINT etapa_numeroorden_check CHECK (NumeroOrden >= 1),          -- RD-07
    TiempoTraslado    INTEGER      NOT NULL CONSTRAINT etapa_tiempotraslado_check CHECK (TiempoTraslado >= 0),   -- RD-09 (minutos)
    TiempoPermanencia INTEGER      NOT NULL CONSTRAINT etapa_tiempopermanencia_check CHECK (TiempoPermanencia >= 0),
    EstadoHito        VARCHAR(80)  NULL,
    MunicipioHito     VARCHAR(80)  NULL,
    ParroquiaHito     VARCHAR(80)  NULL,
    NombreHito        VARCHAR(120) NULL,
    CodigoParada      VARCHAR(20)  NULL,
    CONSTRAINT etapa_pkey PRIMARY KEY (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden),
    -- RR-B-01 (RE-01): un hito (FK completa) o una parada, nunca ambos ni ninguno.
    CONSTRAINT chk_etapa_hito_o_parada CHECK (
        (EstadoHito IS NOT NULL AND MunicipioHito IS NOT NULL AND ParroquiaHito IS NOT NULL
         AND NombreHito IS NOT NULL AND CodigoParada IS NULL)
     OR (EstadoHito IS NULL AND MunicipioHito IS NULL AND ParroquiaHito IS NULL
         AND NombreHito IS NULL AND CodigoParada IS NOT NULL)),
    CONSTRAINT fk_etapa_ruta FOREIGN KEY (NombreEstado, NombreMunicipio, NombreRuta)
        REFERENCES ruta (NombreEstado, NombreMunicipio, NombreRuta) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_etapa_parada FOREIGN KEY (CodigoParada)
        REFERENCES parada (CodigoParada) ON UPDATE CASCADE ON DELETE RESTRICT
);
COMMENT ON TABLE etapa IS 'B-06 · Etapa ordenada de una ruta · Autoría: Aaron Rojas';

-- B-10 TRANSITA — M:N ETAPA – TRAMO con su atributo Secuencia.
CREATE TABLE transita (
    NombreEstado    VARCHAR(80)  NOT NULL,
    NombreMunicipio VARCHAR(80)  NOT NULL,
    NombreRuta      VARCHAR(120) NOT NULL,
    NumeroOrden     INTEGER      NOT NULL,
    CodigoVia       VARCHAR(20)  NOT NULL,
    NumeroTramo     INTEGER      NOT NULL,
    Secuencia       INTEGER      NOT NULL CONSTRAINT transita_secuencia_check CHECK (Secuencia >= 1),
    CONSTRAINT transita_pkey PRIMARY KEY
        (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, CodigoVia, NumeroTramo),
    CONSTRAINT fk_transita_etapa FOREIGN KEY (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden)
        REFERENCES etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_transita_tramo FOREIGN KEY (CodigoVia, NumeroTramo)
        REFERENCES tramo (CodigoVia, NumeroTramo) ON UPDATE CASCADE ON DELETE RESTRICT
);
COMMENT ON TABLE transita IS 'B-10 · M:N TRANSITA (camino de tramos de una etapa) · Autoría: Aaron Rojas';

-- B-13 ASOCIADA_A — M:N PARADA (1,N) – TRAMO (0,N).
CREATE TABLE asociada_a (
    CodigoParada VARCHAR(20) NOT NULL,
    CodigoVia    VARCHAR(20) NOT NULL,
    NumeroTramo  INTEGER     NOT NULL,
    CONSTRAINT asociada_a_pkey PRIMARY KEY (CodigoParada, CodigoVia, NumeroTramo),
    CONSTRAINT fk_asociada_parada FOREIGN KEY (CodigoParada)
        REFERENCES parada (CodigoParada) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_asociada_tramo FOREIGN KEY (CodigoVia, NumeroTramo)
        REFERENCES tramo (CodigoVia, NumeroTramo) ON UPDATE CASCADE ON DELETE CASCADE
);
COMMENT ON TABLE asociada_a IS 'B-13 · M:N ASOCIADA_A · Autoría: Aaron Rojas';

-- B-14 CERCANA_A — M:N PARADA – HITO con DistanciaCaminando (D-14). La FK a HITO va en 04b.
CREATE TABLE cercana_a (
    CodigoParada       VARCHAR(20)  NOT NULL,
    EstadoHito         VARCHAR(80)  NOT NULL,
    MunicipioHito      VARCHAR(80)  NOT NULL,
    ParroquiaHito      VARCHAR(80)  NOT NULL,
    NombreHito         VARCHAR(120) NOT NULL,
    DistanciaCaminando NUMERIC(8,2) NOT NULL
        CONSTRAINT cercana_a_distanciacaminando_check CHECK (DistanciaCaminando >= 0),            -- RD-09
    CONSTRAINT cercana_a_pkey PRIMARY KEY (CodigoParada, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito),
    CONSTRAINT fk_cercana_parada FOREIGN KEY (CodigoParada)
        REFERENCES parada (CodigoParada) ON UPDATE CASCADE ON DELETE CASCADE
);
COMMENT ON TABLE cercana_a IS 'B-14 · M:N CERCANA_A · Autoría: Aaron Rojas';

-- B-15 INCIDENCIA — número de reporte correlativo (SERIAL). AFECTA_HITO y AFECTA_TRAMO
-- son (0,1); REPORTA es (1,1). Las FK a HITO y USUARIO van en 04b.
CREATE TABLE incidencia (
    NumeroReporte           SERIAL       NOT NULL,
    FechaHoraDeteccion      TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FechaEstimadaResolucion TIMESTAMP    NOT NULL,
    Narrativa               TEXT         NOT NULL,
    Estatus                 VARCHAR(20)  NOT NULL DEFAULT 'preliminar'
        CONSTRAINT incidencia_estatus_check CHECK (Estatus IN ('preliminar', 'activo', 'resuelto')),  -- RD-14 (P-02)
    Severidad               VARCHAR(15)  NOT NULL
        CONSTRAINT incidencia_severidad_check CHECK (Severidad IN ('bajo', 'medio', 'crítico')),       -- RD-14
    EstadoHito              VARCHAR(80)  NULL,
    MunicipioHito           VARCHAR(80)  NULL,
    ParroquiaHito           VARCHAR(80)  NULL,
    NombreHito              VARCHAR(120) NULL,
    CodigoVia               VARCHAR(20)  NULL,
    NumeroTramo             INTEGER      NULL,
    IdUsuarioReporta        INTEGER      NOT NULL,
    CONSTRAINT incidencia_pkey PRIMARY KEY (NumeroReporte),
    -- RR-B-02 (RE-02): afecta un hito o un tramo, cada FK completa, nunca ambos ni ninguno.
    CONSTRAINT chk_incidencia_afecta CHECK (
        (EstadoHito IS NOT NULL AND MunicipioHito IS NOT NULL AND ParroquiaHito IS NOT NULL
         AND NombreHito IS NOT NULL AND CodigoVia IS NULL AND NumeroTramo IS NULL)
     OR (EstadoHito IS NULL AND MunicipioHito IS NULL AND ParroquiaHito IS NULL
         AND NombreHito IS NULL AND CodigoVia IS NOT NULL AND NumeroTramo IS NOT NULL)),
    -- Regla añadida por el autor: la resolución estimada no es anterior a la detección.
    CONSTRAINT chk_incidencia_fechas CHECK (FechaEstimadaResolucion >= FechaHoraDeteccion),
    CONSTRAINT fk_incidencia_tramo FOREIGN KEY (CodigoVia, NumeroTramo)
        REFERENCES tramo (CodigoVia, NumeroTramo) ON UPDATE CASCADE ON DELETE RESTRICT
);
COMMENT ON TABLE incidencia IS 'B-15 · Incidencia en ruta · Autoría: Aaron Rojas';

-- B-16 PRORROGA — débil de INCIDENCIA (SE_PRORROGA).
CREATE TABLE prorroga (
    NumeroReporte        INTEGER   NOT NULL,
    NumeroProrroga       INTEGER   NOT NULL CONSTRAINT prorroga_numeroprorroga_check CHECK (NumeroProrroga >= 1),
    NuevaFechaResolucion TIMESTAMP NOT NULL,
    Justificacion        TEXT      NOT NULL,
    CONSTRAINT prorroga_pkey PRIMARY KEY (NumeroReporte, NumeroProrroga),
    CONSTRAINT fk_prorroga_incidencia FOREIGN KEY (NumeroReporte)
        REFERENCES incidencia (NumeroReporte) ON UPDATE CASCADE ON DELETE CASCADE
);
COMMENT ON TABLE prorroga IS 'B-16 · Prórroga de una incidencia · Autoría: Aaron Rojas';

-- B-17 GESTIONA — 1:N parcial con atributos; PK NumeroReporte ⇒ a lo sumo un
-- funcionario gestiona cada incidencia (D-07). La FK a FUNCIONARIO va en 04b.
CREATE TABLE gestiona (
    NumeroReporte       INTEGER     NOT NULL,
    CedulaFuncionario   VARCHAR(20) NOT NULL,
    FechaHoraValidacion TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FechaHoraCierre     TIMESTAMP   NULL,
    CONSTRAINT gestiona_pkey PRIMARY KEY (NumeroReporte),
    CONSTRAINT chk_gestiona_fechas CHECK (FechaHoraCierre IS NULL OR FechaHoraCierre >= FechaHoraValidacion), -- RR-B-12 (b)
    CONSTRAINT fk_gestiona_incidencia FOREIGN KEY (NumeroReporte)
        REFERENCES incidencia (NumeroReporte) ON UPDATE CASCADE ON DELETE CASCADE
);
COMMENT ON TABLE gestiona IS 'B-17 · Validación y cierre de incidencias por funcionarios · Autoría: Aaron Rojas';

-- B-18 NOTIFICACION — RECIBE → USUARIO (1,1). La FK a USUARIO va en 04b.
CREATE TABLE notificacion (
    IdNotificacion   SERIAL       NOT NULL,
    Titulo           VARCHAR(120) NOT NULL,
    Mensaje          TEXT         NOT NULL,
    FechaHoraEmision TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    TipoNotificacion VARCHAR(30)  NOT NULL
        CONSTRAINT notificacion_tiponotificacion_check CHECK (TipoNotificacion IN
        ('hito_cerrado', 'obstáculo_ruta', 'credencial_vencida', 'promoción_vigente')),            -- RD-25
    EstatusLectura   VARCHAR(15)  NOT NULL DEFAULT 'no leído'
        CONSTRAINT notificacion_estatuslectura_check CHECK (EstatusLectura IN ('leído', 'no leído')),
    IdUsuario        INTEGER      NOT NULL,
    CONSTRAINT notificacion_pkey PRIMARY KEY (IdNotificacion)
);
COMMENT ON TABLE notificacion IS 'B-18 · Notificación a un usuario (VA-B-01) · Autoría: Aaron Rojas';
