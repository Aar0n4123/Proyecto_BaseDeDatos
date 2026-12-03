-- ============================================================================
-- RutasVenezuela · Segunda entrega · Grupo 5 · NRC 17392
-- 01_modulo_a_stephany.sql — Módulo A: territorio, hitos y experiencia del visitante
-- Autoría: Stephany Trias (relaciones A-01 a A-13 de la sección 8.4)
--
-- Contenido: CREATE TABLE de las 13 relaciones del módulo con sus PK, NOT NULL,
-- UNIQUE, CHECK y las FK INTERNAS del módulo. Las FK hacia los módulos B y C
-- (RECORRIDO y EVALUACIÓN → RUTA; RECORRIDO, VISITA y EVALUACIÓN → VISITANTE)
-- se agregan con ALTER TABLE en 04a_triggers_stephany.sql, porque los tres
-- módulos se referencian en ciclo y ningún orden de CREATE las permitiría.
--
-- Convenciones del grupo (iguales en los tres módulos):
--   · Nombres de la Tabla 8.1 sin acentos ni comillas (PostgreSQL los guarda en minúsculas).
--   · Coordenadas NUMERIC(9,6): decimal exacto, 6 decimales ≈ 11 cm (RD-01, RD-02).
--   · ON UPDATE CASCADE en toda FK que use nombres: si se corrige el nombre de un
--     estado, municipio o parroquia, el cambio se propaga (REQ-A-01 a REQ-A-03).
--   · ON DELETE CASCADE solo de una dueña hacia sus débiles y multivaluados;
--     RESTRICT donde borrar destruiría historial (criterio de la sección 8.1).
-- ============================================================================

-- ---------------------------------------------------------------------------
-- A-01 ESTADO — entidad fuerte; su único atributo es la clave.
-- ---------------------------------------------------------------------------
CREATE TABLE estado (
    NombreEstado VARCHAR(80) NOT NULL,
    CONSTRAINT estado_pkey PRIMARY KEY (NombreEstado)
);
COMMENT ON TABLE estado IS 'A-01 · Entidad federal de Venezuela · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- A-02 MUNICIPIO — débil de ESTADO (COMPRENDE). La clave compuesta permite que
-- existan varios municipios Sucre o Libertador, cada uno en un estado distinto.
-- ---------------------------------------------------------------------------
CREATE TABLE municipio (
    NombreEstado    VARCHAR(80) NOT NULL,
    NombreMunicipio VARCHAR(80) NOT NULL,
    CONSTRAINT municipio_pkey PRIMARY KEY (NombreEstado, NombreMunicipio),
    -- CASCADE: REQ-A-01 D, «sus municipios y parroquias se eliminan con él».
    CONSTRAINT fk_municipio_estado FOREIGN KEY (NombreEstado)
        REFERENCES estado (NombreEstado) ON UPDATE CASCADE ON DELETE CASCADE
);
COMMENT ON TABLE municipio IS 'A-02 · Débil de ESTADO · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- A-03 PARROQUIA — débil de MUNICIPIO (CONTIENE). Distingue las decenas de
-- parroquias San José por su municipio y su estado.
-- ---------------------------------------------------------------------------
CREATE TABLE parroquia (
    NombreEstado    VARCHAR(80) NOT NULL,
    NombreMunicipio VARCHAR(80) NOT NULL,
    NombreParroquia VARCHAR(80) NOT NULL,
    CONSTRAINT parroquia_pkey PRIMARY KEY (NombreEstado, NombreMunicipio, NombreParroquia),
    CONSTRAINT fk_parroquia_municipio FOREIGN KEY (NombreEstado, NombreMunicipio)
        REFERENCES municipio (NombreEstado, NombreMunicipio) ON UPDATE CASCADE ON DELETE CASCADE
);
COMMENT ON TABLE parroquia IS 'A-03 · Débil de MUNICIPIO · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- A-04 HITO — débil de PARROQUIA (D-01). La clave garantiza por estructura que
-- ningún nombre se repita en la misma parroquia. Las coordenadas NO son clave,
-- así que dos hitos pueden compartir latitud y longitud (niveles de un edificio).
-- ---------------------------------------------------------------------------
CREATE TABLE hito (
    NombreEstado       VARCHAR(80)  NOT NULL,
    NombreMunicipio    VARCHAR(80)  NOT NULL,
    NombreParroquia    VARCHAR(80)  NOT NULL,
    NombreHito         VARCHAR(120) NOT NULL,
    Descripcion        TEXT         NOT NULL,
    EstadoOperativo    VARCHAR(30)  NOT NULL
        CONSTRAINT hito_estadooperativo_check CHECK (EstadoOperativo IN
        ('disponible', 'en restauración', 'clausurado temporalmente', 'cerrado permanentemente')), -- RD-11
    LibreAcceso        BOOLEAN      NOT NULL,                                                   -- RD-24
    Latitud            NUMERIC(9,6) NOT NULL
        CONSTRAINT hito_latitud_check  CHECK (Latitud  BETWEEN -90  AND 90),                    -- RD-01
    Longitud           NUMERIC(9,6) NOT NULL
        CONSTRAINT hito_longitud_check CHECK (Longitud BETWEEN -180 AND 180),                   -- RD-02
    Elevacion          NUMERIC(8,2) NOT NULL
        CONSTRAINT hito_elevacion_check CHECK (Elevacion >= 0),     -- regla añadida: en Venezuela no hay puntos bajo el nivel del mar
    AlturaEnEstructura NUMERIC(6,2) NULL
        CONSTRAINT hito_alturaenestructura_check CHECK (AlturaEnEstructura >= 0),               -- RD-03
    CONSTRAINT hito_pkey PRIMARY KEY (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito),
    -- RESTRICT: REQ-A-03 D, una parroquia solo se elimina si no tiene hitos.
    CONSTRAINT fk_hito_parroquia FOREIGN KEY (NombreEstado, NombreMunicipio, NombreParroquia)
        REFERENCES parroquia (NombreEstado, NombreMunicipio, NombreParroquia)
        ON UPDATE CASCADE ON DELETE RESTRICT
);
COMMENT ON TABLE hito IS 'A-04 · Punto de interés turístico, cultural o natural · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- A-05 HITO_HORARIO_VISITA — multivaluado compuesto y opcional HorarioVisita.
-- PK = clave del hito + todos los componentes (regla de traducción de la clase).
-- Como la PK incluye las horas, por sí sola no impide dos horarios el mismo día:
-- el UNIQUE (hito, día) implementa RR-A-06 (b), como indica la sección 8.7.1.
-- ---------------------------------------------------------------------------
CREATE TABLE hito_horario_visita (
    NombreEstado    VARCHAR(80)  NOT NULL,
    NombreMunicipio VARCHAR(80)  NOT NULL,
    NombreParroquia VARCHAR(80)  NOT NULL,
    NombreHito      VARCHAR(120) NOT NULL,
    DiaSemana       VARCHAR(10)  NOT NULL
        CONSTRAINT horario_diasemana_check CHECK (DiaSemana IN
        ('lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo')),        -- RD-21
    HoraApertura    TIME         NOT NULL,
    HoraCierre      TIME         NOT NULL,
    CONSTRAINT hito_horario_visita_pkey PRIMARY KEY
        (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito, DiaSemana, HoraApertura, HoraCierre),
    CONSTRAINT horario_apertura_cierre_check CHECK (HoraApertura < HoraCierre),              -- RR-A-06 (a)
    CONSTRAINT horario_un_horario_por_dia UNIQUE
        (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito, DiaSemana),            -- RR-A-06 (b)
    -- CASCADE: un multivaluado no existe sin su dueño (REQ-A-04 D).
    CONSTRAINT fk_horario_hito FOREIGN KEY (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito)
        REFERENCES hito (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito)
        ON UPDATE CASCADE ON DELETE CASCADE
);
COMMENT ON TABLE hito_horario_visita IS 'A-05 · Multivaluado HorarioVisita de HITO · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- A-06 CATEGORIA — catálogo único para hitos y rutas (D-11).
-- ---------------------------------------------------------------------------
CREATE TABLE categoria (
    NombreCategoria VARCHAR(60) NOT NULL,
    Descripcion     TEXT        NOT NULL,
    CONSTRAINT categoria_pkey PRIMARY KEY (NombreCategoria)
);
COMMENT ON TABLE categoria IS 'A-06 · Catálogo de categorías de hitos y rutas · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- A-07 CLASIFICA_HITO — M:N HITO (1,N) – CATEGORÍA (0,N).
-- El mínimo 1 del lado de HITO (RR-A-03) lo garantiza un trigger diferido en 04a.
-- ---------------------------------------------------------------------------
CREATE TABLE clasifica_hito (
    EstadoHito      VARCHAR(80)  NOT NULL,
    MunicipioHito   VARCHAR(80)  NOT NULL,
    ParroquiaHito   VARCHAR(80)  NOT NULL,
    NombreHito      VARCHAR(120) NOT NULL,
    NombreCategoria VARCHAR(60)  NOT NULL,
    CONSTRAINT clasifica_hito_pkey PRIMARY KEY
        (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, NombreCategoria),
    CONSTRAINT fk_clasificahito_hito FOREIGN KEY (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito)
        REFERENCES hito (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito)
        ON UPDATE CASCADE ON DELETE CASCADE,
    -- RESTRICT: REQ-A-05 D, una categoría solo se elimina si no clasifica hitos ni rutas.
    CONSTRAINT fk_clasificahito_categoria FOREIGN KEY (NombreCategoria)
        REFERENCES categoria (NombreCategoria) ON UPDATE CASCADE ON DELETE RESTRICT
);
COMMENT ON TABLE clasifica_hito IS 'A-07 · M:N CLASIFICA_HITO · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- A-08 EVENTO — entidad fuerte identificada por código (S-06).
-- ---------------------------------------------------------------------------
CREATE TABLE evento (
    CodigoEvento    VARCHAR(15)  NOT NULL,
    Nombre          VARCHAR(120) NOT NULL,
    Descripcion     TEXT         NOT NULL,
    FechaHoraInicio TIMESTAMP    NOT NULL,
    FechaHoraFin    TIMESTAMP    NOT NULL,
    CONSTRAINT evento_pkey PRIMARY KEY (CodigoEvento),
    CONSTRAINT evento_fechas_check CHECK (FechaHoraFin > FechaHoraInicio)                  -- RR-A-11 (RE-29)
);
COMMENT ON TABLE evento IS 'A-08 · Evento cultural o temporal · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- A-09 SE_CELEBRA_EN — M:N EVENTO (1,N) – HITO (0,N).
-- El mínimo de una sede por evento (RR-A-04) va en un trigger diferido en 04a.
-- ---------------------------------------------------------------------------
CREATE TABLE se_celebra_en (
    CodigoEvento  VARCHAR(15)  NOT NULL,
    EstadoHito    VARCHAR(80)  NOT NULL,
    MunicipioHito VARCHAR(80)  NOT NULL,
    ParroquiaHito VARCHAR(80)  NOT NULL,
    NombreHito    VARCHAR(120) NOT NULL,
    CONSTRAINT se_celebra_en_pkey PRIMARY KEY
        (CodigoEvento, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito),
    -- CASCADE: REQ-A-06 D, al eliminar el evento se eliminan sus filas de SE_CELEBRA_EN.
    CONSTRAINT fk_celebra_evento FOREIGN KEY (CodigoEvento)
        REFERENCES evento (CodigoEvento) ON UPDATE CASCADE ON DELETE CASCADE,
    -- CASCADE: los eventos no impiden borrar un hito (no están en la lista de REQ-A-04 D);
    -- el trigger de RR-A-04 impide dejar un evento sin ninguna sede.
    CONSTRAINT fk_celebra_hito FOREIGN KEY (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito)
        REFERENCES hito (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito)
        ON UPDATE CASCADE ON DELETE CASCADE
);
COMMENT ON TABLE se_celebra_en IS 'A-09 · M:N SE_CELEBRA_EN · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- A-10 ANCLAJE_RA — débil de HITO (TIENE_ANCLAJE), clave parcial NumeroAnclaje (S-15).
-- Posición y Orientación se planarizan. IdRecurso3D es solo la referencia al
-- archivo del modelo 3D (D-12); el archivo vive fuera de la base (sección 1.4).
-- ---------------------------------------------------------------------------
CREATE TABLE anclaje_ra (
    NombreEstado    VARCHAR(80)  NOT NULL,
    NombreMunicipio VARCHAR(80)  NOT NULL,
    NombreParroquia VARCHAR(80)  NOT NULL,
    NombreHito      VARCHAR(120) NOT NULL,
    NumeroAnclaje   INTEGER      NOT NULL CONSTRAINT anclaje_numero_check CHECK (NumeroAnclaje >= 1),
    IdRecurso3D     VARCHAR(120) NOT NULL,
    RadioActivacion NUMERIC(6,2) NOT NULL CONSTRAINT anclaje_radio_check  CHECK (RadioActivacion > 0), -- RD-05
    Escala          NUMERIC(5,2) NOT NULL CONSTRAINT anclaje_escala_check CHECK (Escala > 0),          -- RD-05
    Latitud         NUMERIC(9,6) NOT NULL CONSTRAINT anclaje_latitud_check  CHECK (Latitud  BETWEEN -90  AND 90),  -- RD-01
    Longitud        NUMERIC(9,6) NOT NULL CONSTRAINT anclaje_longitud_check CHECK (Longitud BETWEEN -180 AND 180), -- RD-02
    AltitudSuelo    NUMERIC(6,2) NOT NULL CONSTRAINT anclaje_altitud_check  CHECK (AltitudSuelo >= 0),             -- RD-03
    Azimut          NUMERIC(5,2) NOT NULL CONSTRAINT anclaje_azimut_check   CHECK (Azimut >= 0 AND Azimut < 360),  -- RD-04
    Inclinacion     NUMERIC(5,2) NOT NULL CONSTRAINT anclaje_inclinacion_check CHECK (Inclinacion BETWEEN -90 AND 90),
    Rotacion        NUMERIC(5,2) NOT NULL CONSTRAINT anclaje_rotacion_check CHECK (Rotacion BETWEEN -180 AND 180),
    CONSTRAINT anclaje_ra_pkey PRIMARY KEY
        (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito, NumeroAnclaje),
    -- CASCADE: REQ-A-07 D, el anclaje se elimina cuando se borra su hito.
    CONSTRAINT fk_anclaje_hito FOREIGN KEY (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito)
        REFERENCES hito (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito)
        ON UPDATE CASCADE ON DELETE CASCADE
);
COMMENT ON TABLE anclaje_ra IS 'A-10 · Punto de anclaje de realidad aumentada · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- A-11 RECORRIDO — débil de VISITANTE (REALIZA), clave parcial FechaHoraInicio (D-06).
-- SIGUE → RUTA es (1,1): FK obligatoria. Ambas FK son hacia otros módulos → 04a.
-- ---------------------------------------------------------------------------
CREATE TABLE recorrido (
    TipoDocumento   VARCHAR(20)  NOT NULL,
    NumeroDocumento VARCHAR(30)  NOT NULL,
    FechaHoraInicio TIMESTAMP    NOT NULL,
    FechaHoraFin    TIMESTAMP    NULL,
    Estatus         VARCHAR(15)  NOT NULL DEFAULT 'en curso'          -- REQ-A-08 C: nace «en curso»
        CONSTRAINT recorrido_estatus_check CHECK (Estatus IN ('en curso', 'completado', 'abandonado')), -- RD-16
    EstadoRuta      VARCHAR(80)  NOT NULL,
    MunicipioRuta   VARCHAR(80)  NOT NULL,
    NombreRuta      VARCHAR(120) NOT NULL,
    CONSTRAINT recorrido_pkey PRIMARY KEY (TipoDocumento, NumeroDocumento, FechaHoraInicio),
    -- RR-A-10 (RE-28): sin fin ⟺ en curso; si hay fin, es posterior al inicio.
    CONSTRAINT recorrido_fin_check CHECK (
        ((Estatus = 'en curso') = (FechaHoraFin IS NULL))
        AND (FechaHoraFin IS NULL OR FechaHoraFin > FechaHoraInicio))
);
COMMENT ON TABLE recorrido IS 'A-11 · Recorrido de una ruta realizado por un visitante · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- A-12 VISITA — débil de VISITANTE (REGISTRA), clave parcial FechaHora (D-06).
-- OCURRE_EN → HITO es (1,1): FK obligatoria (interna, se declara aquí).
-- ---------------------------------------------------------------------------
CREATE TABLE visita (
    TipoDocumento   VARCHAR(20)  NOT NULL,
    NumeroDocumento VARCHAR(30)  NOT NULL,
    FechaHora       TIMESTAMP    NOT NULL,
    EstadoHito      VARCHAR(80)  NOT NULL,
    MunicipioHito   VARCHAR(80)  NOT NULL,
    ParroquiaHito   VARCHAR(80)  NOT NULL,
    NombreHito      VARCHAR(120) NOT NULL,
    CONSTRAINT visita_pkey PRIMARY KEY (TipoDocumento, NumeroDocumento, FechaHora),
    -- RESTRICT: REQ-A-04 D, un hito con visitas no se borra (se marca «cerrado permanentemente»).
    CONSTRAINT fk_visita_hito FOREIGN KEY (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito)
        REFERENCES hito (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito)
        ON UPDATE CASCADE ON DELETE RESTRICT
);
COMMENT ON TABLE visita IS 'A-12 · Paso registrado de un visitante por un hito · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- A-13 EVALUACION — entidad fuerte. EVALÚA_RUTA y EVALÚA_HITO son (0,1): FK que
-- admiten NULL. RecorridoVerificado es derivado y NO se almacena (D-10): se
-- calcula en una vista (RR-A-09). Que solo se evalúe lo recorrido o visitado
-- (RR-A-08) lo garantiza un trigger en 04a.
-- ---------------------------------------------------------------------------
CREATE TABLE evaluacion (
    CodigoEvaluacion SERIAL       NOT NULL,              -- «código de reseña único», correlativo
    Calificacion     SMALLINT     NOT NULL CONSTRAINT evaluacion_calificacion_check CHECK (Calificacion BETWEEN 1 AND 5), -- RD-06
    IndiceSeguridad  SMALLINT     NOT NULL CONSTRAINT evaluacion_indice_check CHECK (IndiceSeguridad BETWEEN 1 AND 5),  -- RD-06
    FechaEmision     DATE         NOT NULL DEFAULT CURRENT_DATE,
    Opinion          TEXT         NOT NULL,
    TipoDocumento    VARCHAR(20)  NOT NULL,
    NumeroDocumento  VARCHAR(30)  NOT NULL,
    EstadoRuta       VARCHAR(80)  NULL,
    MunicipioRuta    VARCHAR(80)  NULL,
    NombreRuta       VARCHAR(120) NULL,
    EstadoHito       VARCHAR(80)  NULL,
    MunicipioHito    VARCHAR(80)  NULL,
    ParroquiaHito    VARCHAR(80)  NULL,
    NombreHito       VARCHAR(120) NULL,
    CONSTRAINT evaluacion_pkey PRIMARY KEY (CodigoEvaluacion),
    -- RR-A-07 (RE-03), parte (a): cada FK compuesta, completa o vacía.
    CONSTRAINT evaluacion_fk_ruta_completa CHECK (
        num_nulls(EstadoRuta, MunicipioRuta, NombreRuta) IN (0, 3)),
    CONSTRAINT evaluacion_fk_hito_completa CHECK (
        num_nulls(EstadoHito, MunicipioHito, ParroquiaHito, NombreHito) IN (0, 4)),
    -- RR-A-07, parte (b): exactamente una ruta o un hito, nunca ambos ni ninguno.
    CONSTRAINT evaluacion_ruta_o_hito CHECK (num_nonnulls(NombreRuta, NombreHito) = 1),
    -- RESTRICT: un hito evaluado no se borra (REQ-A-04 D). MATCH FULL refuerza (a).
    CONSTRAINT fk_evaluacion_hito FOREIGN KEY (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito)
        REFERENCES hito (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito)
        MATCH FULL ON UPDATE CASCADE ON DELETE RESTRICT
);
COMMENT ON TABLE evaluacion IS 'A-13 · Evaluación verificada de una ruta o un hito · Autoría: Stephany Trias';
