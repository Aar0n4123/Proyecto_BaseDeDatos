-- ============================================================================
-- RutasVenezuela · Segunda entrega · Grupo 5 · NRC 17392
-- 03_modulo_c_nadibeth.sql — Módulo C: actores, comercio y boletería
-- Autoría: Nadibeth Buiz (relaciones C-01 a C-15 de la sección 8.6)
--
-- Contenido: CREATE TABLE de las 15 relaciones del módulo con sus FK internas.
-- Las FK hacia los módulos A y B (GUIA → MUNICIPIO; ADSCRITO_A y EXPERIENCIA → RUTA;
-- INCLUYE_HITO y CREDENCIAL → HITO) se agregan en 04c_triggers_nadibeth.sql.
--
-- Cambios respecto a lo que había en Supabase:
--   · INSTITUCION se rehízo según C-09: DenominacionOficial (única), NivelTerritorial,
--     DecretoAdscripcion y CedulaEnlace (TIENE_ENLACE). Se eliminan las columnas que no
--     estaban en el diseño (nombre, tipo, correo y teléfono de contacto).
--   · VISITANTE recibe los CHECK de tipo de documento y grupo sanguíneo (RD-21, RD-22).
--   · USUARIO exige que la contraseña esté guardada como hash bcrypt (C-01).
-- ============================================================================

-- ---------------------------------------------------------------------------
-- C-01 USUARIO — categoría USUARIO; IdUsuario es la clave sustituta que pide la
-- regla de traducción de categorías (las superclases tienen claves distintas).
-- ---------------------------------------------------------------------------
CREATE TABLE usuario (
    IdUsuario  SERIAL       NOT NULL,
    Contrasena VARCHAR(255) NOT NULL,
    CONSTRAINT usuario_pkey PRIMARY KEY (IdUsuario),
    -- C-01: «la contraseña se almacenará cifrada (hash), nunca en texto plano».
    -- Un hash bcrypt (crypt(clave, gen_salt('bf'))) siempre empieza por $2a$, $2b$ o $2y$.
    CONSTRAINT usuario_contrasena_hash_check CHECK (Contrasena ~ '^\$2[aby]\$')
);
COMMENT ON TABLE usuario IS 'C-01 · Cuenta de acceso de cualquier actor · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C-02 VISITANTE — entidad fuerte; la clave compuesta Documento se planariza.
-- IdUsuario NOT NULL porque la categoría es total; UNIQUE porque ninguna cuenta se comparte.
-- ---------------------------------------------------------------------------
CREATE TABLE visitante (
    TipoDocumento      VARCHAR(20) NOT NULL
        CONSTRAINT visitante_tipodocumento_check CHECK (TipoDocumento IN ('cédula', 'pasaporte')),  -- RD-21
    NumeroDocumento    VARCHAR(30) NOT NULL,
    Nombres            VARCHAR(80) NOT NULL,
    Apellidos          VARCHAR(80) NOT NULL,
    PaisOrigen         VARCHAR(60) NOT NULL,
    IdiomaNativo       VARCHAR(50) NOT NULL,
    TelefonoEmergencia VARCHAR(30) NOT NULL,
    GrupoSanguineo     VARCHAR(5)  NOT NULL
        CONSTRAINT visitante_gruposanguineo_check CHECK (GrupoSanguineo IN
        ('A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-')),                                        -- RD-22
    IdUsuario          INTEGER     NOT NULL,
    CONSTRAINT visitante_pkey PRIMARY KEY (TipoDocumento, NumeroDocumento),
    CONSTRAINT visitante_idusuario_key UNIQUE (IdUsuario),
    CONSTRAINT fk_visitante_usuario FOREIGN KEY (IdUsuario)
        REFERENCES usuario (IdUsuario) ON UPDATE CASCADE ON DELETE RESTRICT
);
COMMENT ON TABLE visitante IS 'C-02 · Visitante o turista · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C-03 VISITANTE_ACCESIBILIDAD — multivaluado opcional EspecificacionesAccesibilidad.
-- ---------------------------------------------------------------------------
CREATE TABLE visitante_accesibilidad (
    TipoDocumento   VARCHAR(20)  NOT NULL,
    NumeroDocumento VARCHAR(30)  NOT NULL,
    Especificacion  VARCHAR(120) NOT NULL,
    CONSTRAINT visitante_accesibilidad_pkey PRIMARY KEY (TipoDocumento, NumeroDocumento, Especificacion),
    CONSTRAINT fk_accesibilidad_visitante FOREIGN KEY (TipoDocumento, NumeroDocumento)
        REFERENCES visitante (TipoDocumento, NumeroDocumento) ON UPDATE CASCADE ON DELETE CASCADE
);
COMMENT ON TABLE visitante_accesibilidad IS 'C-03 · Multivaluado de accesibilidad del visitante · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C-04 GUIA — entidad fuerte; clave compuesta Licencia (RTN + código de licencia).
-- ASIGNADO_A → MUNICIPIO es (1,1): FK obligatoria (va en 04c, es hacia el módulo A).
-- ---------------------------------------------------------------------------
CREATE TABLE guia (
    NumeroRTN        VARCHAR(20)   NOT NULL,
    CodigoLicencia   VARCHAR(20)   NOT NULL,
    Nombres          VARCHAR(80)   NOT NULL,                                                     -- S-01
    Apellidos        VARCHAR(80)   NOT NULL,
    Acreditacion     VARCHAR(120)  NOT NULL,
    AniosTrayectoria SMALLINT      NOT NULL CONSTRAINT guia_aniostrayectoria_check CHECK (AniosTrayectoria >= 0), -- RD-09
    TarifaHoraria    NUMERIC(10,2) NOT NULL CONSTRAINT guia_tarifahoraria_check CHECK (TarifaHoraria > 0),       -- RD-10
    EstadoZona       VARCHAR(80)   NOT NULL,
    MunicipioZona    VARCHAR(80)   NOT NULL,
    IdUsuario        INTEGER       NOT NULL,
    CONSTRAINT guia_pkey PRIMARY KEY (NumeroRTN, CodigoLicencia),
    CONSTRAINT guia_idusuario_key UNIQUE (IdUsuario),
    CONSTRAINT fk_guia_usuario FOREIGN KEY (IdUsuario)
        REFERENCES usuario (IdUsuario) ON UPDATE CASCADE ON DELETE RESTRICT
);
COMMENT ON TABLE guia IS 'C-04 · Guía o baquiano comunitario · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C-05 GUIA_IDIOMA y C-06 GUIA_ESPECIALIDAD — multivaluados obligatorios
-- (al menos una fila por guía: RR-C-11, trigger diferido en 04c).
-- ---------------------------------------------------------------------------
CREATE TABLE guia_idioma (
    NumeroRTN      VARCHAR(20) NOT NULL,
    CodigoLicencia VARCHAR(20) NOT NULL,
    Idioma         VARCHAR(50) NOT NULL,
    CONSTRAINT guia_idioma_pkey PRIMARY KEY (NumeroRTN, CodigoLicencia, Idioma),
    CONSTRAINT fk_idioma_guia FOREIGN KEY (NumeroRTN, CodigoLicencia)
        REFERENCES guia (NumeroRTN, CodigoLicencia) ON UPDATE CASCADE ON DELETE CASCADE
);
COMMENT ON TABLE guia_idioma IS 'C-05 · Multivaluado Idiomas del guía · Autoría: Nadibeth Buiz';

CREATE TABLE guia_especialidad (
    NumeroRTN      VARCHAR(20) NOT NULL,
    CodigoLicencia VARCHAR(20) NOT NULL,
    Especialidad   VARCHAR(80) NOT NULL,
    CONSTRAINT guia_especialidad_pkey PRIMARY KEY (NumeroRTN, CodigoLicencia, Especialidad),
    CONSTRAINT fk_especialidad_guia FOREIGN KEY (NumeroRTN, CodigoLicencia)
        REFERENCES guia (NumeroRTN, CodigoLicencia) ON UPDATE CASCADE ON DELETE CASCADE
);
COMMENT ON TABLE guia_especialidad IS 'C-06 · Multivaluado Especialidades del guía · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C-07 ADSCRITO_A — M:N GUÍA (0,N) – RUTA (0,N). La FK a RUTA va en 04c.
-- ---------------------------------------------------------------------------
CREATE TABLE adscrito_a (
    NumeroRTN      VARCHAR(20)  NOT NULL,
    CodigoLicencia VARCHAR(20)  NOT NULL,
    EstadoRuta     VARCHAR(80)  NOT NULL,
    MunicipioRuta  VARCHAR(80)  NOT NULL,
    NombreRuta     VARCHAR(120) NOT NULL,
    CONSTRAINT adscrito_a_pkey PRIMARY KEY (NumeroRTN, CodigoLicencia, EstadoRuta, MunicipioRuta, NombreRuta),
    CONSTRAINT fk_adscrito_guia FOREIGN KEY (NumeroRTN, CodigoLicencia)
        REFERENCES guia (NumeroRTN, CodigoLicencia) ON UPDATE CASCADE ON DELETE CASCADE
);
COMMENT ON TABLE adscrito_a IS 'C-07 · M:N ADSCRITO_A · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C-08 COMERCIO — entidad fuerte con dos claves: RIF (PK) y RazonSocial (AK).
-- ---------------------------------------------------------------------------
CREATE TABLE comercio (
    RIFComercio            VARCHAR(20)  NOT NULL
        -- RIF de carácter jurídico (enunciado): J-########-#
        CONSTRAINT comercio_rif_check CHECK (RIFComercio ~ '^J-[0-9]{8}-[0-9]$'),
    RazonSocial            VARCHAR(150) NOT NULL,
    CategoriaComercial     VARCHAR(60)  NOT NULL,
    Aforo                  INTEGER      NOT NULL CONSTRAINT comercio_aforo_check CHECK (Aforo > 0),   -- RD-10
    NumeroPermisoSanitario VARCHAR(40)  NOT NULL,
    CuentaBancaria         VARCHAR(20)  NOT NULL
        -- Las cuentas bancarias venezolanas tienen 20 dígitos.
        CONSTRAINT comercio_cuenta_check CHECK (CuentaBancaria ~ '^[0-9]{20}$'),
    HoraApertura           TIME         NOT NULL,
    HoraCierre             TIME         NOT NULL,
    IdUsuario              INTEGER      NOT NULL,
    CONSTRAINT comercio_pkey PRIMARY KEY (RIFComercio),
    CONSTRAINT comercio_razonsocial_key UNIQUE (RazonSocial),                                      -- «razón social (única)»
    CONSTRAINT comercio_idusuario_key UNIQUE (IdUsuario),
    CONSTRAINT comercio_horario_check CHECK (HoraApertura < HoraCierre),                           -- RR-C-12 (RE-29)
    CONSTRAINT fk_comercio_usuario FOREIGN KEY (IdUsuario)
        REFERENCES usuario (IdUsuario) ON UPDATE CASCADE ON DELETE RESTRICT
);
COMMENT ON TABLE comercio IS 'C-08 · Comercio o aliado de servicio · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C-09 INSTITUCION — entidad fuerte con dos claves: RIF (PK) y DenominacionOficial (AK).
-- TIENE_ENLACE (1:1) se traduce como FK obligatoria CedulaEnlace, declarada además
-- única para que ningún funcionario sea enlace de dos instituciones (sección 8.2).
-- La FK del enlace se agrega al final de este archivo, cuando FUNCIONARIO ya existe.
-- ---------------------------------------------------------------------------
CREATE TABLE institucion (
    RIFInstitucion      VARCHAR(20)  NOT NULL
        -- G = ente gubernamental, J = fundación o persona jurídica.
        CONSTRAINT institucion_rif_check CHECK (RIFInstitucion ~ '^[GJ]-[0-9]{8}-[0-9]$'),
    DenominacionOficial VARCHAR(150) NOT NULL,
    NivelTerritorial    VARCHAR(15)  NOT NULL
        CONSTRAINT institucion_nivelterritorial_check CHECK (NivelTerritorial IN
        ('nacional', 'estadal', 'municipal', 'parroquial')),                                         -- RD-23
    DecretoAdscripcion  VARCHAR(120) NOT NULL,
    CedulaEnlace        VARCHAR(20)  NOT NULL,
    IdUsuario           INTEGER      NOT NULL,
    CONSTRAINT institucion_pkey PRIMARY KEY (RIFInstitucion),
    CONSTRAINT institucion_denominacion_key UNIQUE (DenominacionOficial),                          -- «denominación oficial (única)»
    CONSTRAINT institucion_cedulaenlace_key UNIQUE (CedulaEnlace),
    CONSTRAINT institucion_idusuario_key UNIQUE (IdUsuario),
    CONSTRAINT fk_institucion_usuario FOREIGN KEY (IdUsuario)
        REFERENCES usuario (IdUsuario) ON UPDATE CASCADE ON DELETE RESTRICT
);
COMMENT ON TABLE institucion IS 'C-09 · Institución o ente público patrimonial · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C-10 FUNCIONARIO — quinta superclase de USUARIO (D-17, P-03).
-- PERTENECE_A → INSTITUCION es (1,1). CASCADE: REQ-C-05 D, «sus funcionarios se
-- eliminan con ella» (GESTIONA, con RESTRICT, impide borrar si hay historial).
-- El UNIQUE (cédula, RIF) existe para que INSTITUCION pueda apuntar con una FK
-- compuesta a «un funcionario de ESTA institución» (RR-C-14).
-- ---------------------------------------------------------------------------
CREATE TABLE funcionario (
    CedulaFuncionario   VARCHAR(20)  NOT NULL
        CONSTRAINT funcionario_cedula_check CHECK (CedulaFuncionario ~ '^[VE]-[0-9]{6,9}$'),
    Nombres             VARCHAR(80)  NOT NULL,
    Apellidos           VARCHAR(80)  NOT NULL,
    Cargo               VARCHAR(80)  NOT NULL,
    CorreoInstitucional VARCHAR(120) NOT NULL
        CONSTRAINT funcionario_correo_check CHECK (CorreoInstitucional ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
    RIFInstitucion      VARCHAR(20)  NOT NULL,
    IdUsuario           INTEGER      NOT NULL,
    CONSTRAINT funcionario_pkey PRIMARY KEY (CedulaFuncionario),
    CONSTRAINT funcionario_correoinstitucional_key UNIQUE (CorreoInstitucional),
    CONSTRAINT funcionario_idusuario_key UNIQUE (IdUsuario),
    CONSTRAINT funcionario_cedula_institucion_key UNIQUE (CedulaFuncionario, RIFInstitucion),
    CONSTRAINT fk_funcionario_institucion FOREIGN KEY (RIFInstitucion)
        REFERENCES institucion (RIFInstitucion) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_funcionario_usuario FOREIGN KEY (IdUsuario)
        REFERENCES usuario (IdUsuario) ON UPDATE CASCADE ON DELETE RESTRICT
);
COMMENT ON TABLE funcionario IS 'C-10 · Funcionario público de una institución · Autoría: Nadibeth Buiz';

-- TIENE_ENLACE + RR-C-14 (RE-31) de forma DECLARATIVA, sin trigger:
-- la FK compuesta (CedulaEnlace, RIFInstitucion) solo acepta un funcionario cuya
-- institución sea esta misma.
-- DEFERRABLE INITIALLY DEFERRED: INSTITUCION y FUNCIONARIO se apuntan entre sí con
-- FK obligatorias; la verificación se pospone al COMMIT para poder registrar la
-- institución y su primer funcionario en la misma transacción (C-09).
-- ON DELETE NO ACTION (y no RESTRICT): NO ACTION sí se puede diferir, así que se
-- puede cambiar el enlace y borrar al anterior en una misma transacción.
ALTER TABLE institucion
    ADD CONSTRAINT fk_institucion_enlace FOREIGN KEY (CedulaEnlace, RIFInstitucion)
        REFERENCES funcionario (CedulaFuncionario, RIFInstitucion)
        ON UPDATE CASCADE ON DELETE NO ACTION
        DEFERRABLE INITIALLY DEFERRED;

-- ---------------------------------------------------------------------------
-- C-11 SERVICIO — entidad fuerte con código (D-15, S-13). OFRECE → USUARIO (1,1)
-- porque el oferente puede ser comercio, guía o institución (RR-C-13, trigger en 04c).
-- ---------------------------------------------------------------------------
CREATE TABLE servicio (
    CodigoServicio    VARCHAR(15)   NOT NULL,
    NombreServicio    VARCHAR(120)  NOT NULL,
    Tipologia         VARCHAR(40)   NOT NULL,
    Descripcion       TEXT          NOT NULL,
    Precio            NUMERIC(10,2) NOT NULL CONSTRAINT servicio_precio_check CHECK (Precio >= 0),           -- RD-09
    Latitud           NUMERIC(9,6)  NOT NULL CONSTRAINT servicio_latitud_check  CHECK (Latitud  BETWEEN -90  AND 90),
    Longitud          NUMERIC(9,6)  NOT NULL CONSTRAINT servicio_longitud_check CHECK (Longitud BETWEEN -180 AND 180),
    Elevacion         NUMERIC(8,2)  NOT NULL CONSTRAINT servicio_elevacion_check CHECK (Elevacion >= 0),
    IdUsuarioOferente INTEGER       NOT NULL,
    CONSTRAINT servicio_pkey PRIMARY KEY (CodigoServicio),
    CONSTRAINT servicio_nombre_por_oferente_key UNIQUE (IdUsuarioOferente, NombreServicio),      -- RE-32
    -- CASCADE: REQ-C-04 D, los servicios se eliminan con su comercio. INCLUYE_SERVICIO y
    -- CREDENCIAL tienen RESTRICT, así que un servicio vendido o incluido no se pierde.
    CONSTRAINT fk_servicio_oferente FOREIGN KEY (IdUsuarioOferente)
        REFERENCES usuario (IdUsuario) ON UPDATE CASCADE ON DELETE CASCADE
);
COMMENT ON TABLE servicio IS 'C-11 · Servicio ofrecido por un comercio, guía o institución · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C-12 EXPERIENCIA — entidad fuerte; clave compuesta Identificador (Título, FechaActivación).
-- PROMUEVE (0,1) → RIFComercio admite NULL (experiencia originada por un guía, P-06).
-- DIRIGE (1,1) y TRANSCURRE_EN (1,1) → FK obligatorias (la de RUTA va en 04c).
-- ---------------------------------------------------------------------------
CREATE TABLE experiencia (
    Titulo              VARCHAR(120)  NOT NULL,
    FechaActivacion     DATE          NOT NULL,
    Descripcion         TEXT          NOT NULL,
    PrecioTotal         NUMERIC(10,2) NOT NULL CONSTRAINT experiencia_precio_check CHECK (PrecioTotal >= 0),          -- RD-09
    -- «el cupo mínimo de atención debe ser de al menos una persona» (enunciado, RD-07)
    CupoMaximo          INTEGER       NOT NULL CONSTRAINT experiencia_cupo_check CHECK (CupoMaximo >= 1),
    PorcentajeDescuento NUMERIC(5,2)  NOT NULL CONSTRAINT experiencia_descuento_check
                                               CHECK (PorcentajeDescuento BETWEEN 0 AND 100),                    -- RD-08
    FechaVencimiento    DATE          NOT NULL,
    CodigoPromocional   VARCHAR(20)   NULL,
    RIFComercio         VARCHAR(20)   NULL,
    NumeroRTN           VARCHAR(20)   NOT NULL,
    CodigoLicencia      VARCHAR(20)   NOT NULL,
    EstadoRuta          VARCHAR(80)   NOT NULL,
    MunicipioRuta       VARCHAR(80)   NOT NULL,
    NombreRuta          VARCHAR(120)  NOT NULL,
    CONSTRAINT experiencia_pkey PRIMARY KEY (Titulo, FechaActivacion),
    CONSTRAINT experiencia_vigencia_check CHECK (FechaVencimiento > FechaActivacion),             -- RR-C-05 (RE-08)
    -- Regla añadida: un código promocional canjea una sola experiencia (UNIQUE admite varios NULL).
    CONSTRAINT experiencia_codigopromocional_key UNIQUE (CodigoPromocional),
    -- RESTRICT: REQ-C-04 D y REQ-C-03 D, no se borra un comercio o un guía con experiencias.
    CONSTRAINT fk_experiencia_comercio FOREIGN KEY (RIFComercio)
        REFERENCES comercio (RIFComercio) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_experiencia_guia FOREIGN KEY (NumeroRTN, CodigoLicencia)
        REFERENCES guia (NumeroRTN, CodigoLicencia) ON UPDATE CASCADE ON DELETE RESTRICT
);
COMMENT ON TABLE experiencia IS 'C-12 · Experiencia turística promocional · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C-13 INCLUYE_HITO y C-14 INCLUYE_SERVICIO — M:N de EXPERIENCIA.
-- CASCADE desde EXPERIENCIA (REQ-C-07 D: sus inclusiones se eliminan con ella).
-- Que haya al menos un hito o un servicio (RR-C-04) va en un trigger diferido en 04c.
-- ---------------------------------------------------------------------------
CREATE TABLE incluye_hito (
    Titulo          VARCHAR(120) NOT NULL,
    FechaActivacion DATE         NOT NULL,
    EstadoHito      VARCHAR(80)  NOT NULL,
    MunicipioHito   VARCHAR(80)  NOT NULL,
    ParroquiaHito   VARCHAR(80)  NOT NULL,
    NombreHito      VARCHAR(120) NOT NULL,
    CONSTRAINT incluye_hito_pkey PRIMARY KEY
        (Titulo, FechaActivacion, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito),
    CONSTRAINT fk_incluyehito_experiencia FOREIGN KEY (Titulo, FechaActivacion)
        REFERENCES experiencia (Titulo, FechaActivacion) ON UPDATE CASCADE ON DELETE CASCADE
);
COMMENT ON TABLE incluye_hito IS 'C-13 · M:N INCLUYE_HITO · Autoría: Nadibeth Buiz';

CREATE TABLE incluye_servicio (
    Titulo          VARCHAR(120) NOT NULL,
    FechaActivacion DATE         NOT NULL,
    CodigoServicio  VARCHAR(15)  NOT NULL,
    CONSTRAINT incluye_servicio_pkey PRIMARY KEY (Titulo, FechaActivacion, CodigoServicio),
    CONSTRAINT fk_incluyeservicio_experiencia FOREIGN KEY (Titulo, FechaActivacion)
        REFERENCES experiencia (Titulo, FechaActivacion) ON UPDATE CASCADE ON DELETE CASCADE,
    -- RESTRICT: REQ-C-06 D, un servicio incluido en experiencias no se retira.
    CONSTRAINT fk_incluyeservicio_servicio FOREIGN KEY (CodigoServicio)
        REFERENCES servicio (CodigoServicio) ON UPDATE CASCADE ON DELETE RESTRICT
);
COMMENT ON TABLE incluye_servicio IS 'C-14 · M:N INCLUYE_SERVICIO · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C-15 CREDENCIAL — entidad fuerte. DA_ACCESO (0,1) y RESERVA (0,1) son FK que admiten
-- NULL (la de HITO va en 04c); ADQUIERE y VALIDA_ENTRADA son (1,1).
-- El código alfanumérico se genera solo (DEFAULT); la PK garantiza que no se repita.
-- ---------------------------------------------------------------------------
CREATE TABLE credencial (
    CodigoCredencial      VARCHAR(12)   NOT NULL
        DEFAULT ('CR-' || upper(substr(md5(random()::text || clock_timestamp()::text), 1, 9))),
    FechaHoraProgramada   TIMESTAMP     NOT NULL,
    MontoAbonado          NUMERIC(10,2) NOT NULL CONSTRAINT credencial_monto_check CHECK (MontoAbonado >= 0),               -- RD-09
    CantidadBeneficiarios INTEGER       NOT NULL CONSTRAINT credencial_beneficiarios_check CHECK (CantidadBeneficiarios >= 1), -- RD-07
    Estatus               VARCHAR(10)   NOT NULL DEFAULT 'emitido'          -- REQ-C-08 C: nace «emitido»
        CONSTRAINT credencial_estatus_check CHECK (Estatus IN ('emitido', 'canjeado', 'cancelado', 'vencido')), -- RD-15
    FechaHoraCanje        TIMESTAMP     NULL,                                                    -- S-03
    TipoDocumento         VARCHAR(20)   NOT NULL,
    NumeroDocumento       VARCHAR(30)   NOT NULL,
    EstadoHito            VARCHAR(80)   NULL,
    MunicipioHito         VARCHAR(80)   NULL,
    ParroquiaHito         VARCHAR(80)   NULL,
    NombreHito            VARCHAR(120)  NULL,
    CodigoServicio        VARCHAR(15)   NULL,
    IdUsuarioValidador    INTEGER       NOT NULL,
    CONSTRAINT credencial_pkey PRIMARY KEY (CodigoCredencial),
    -- RR-C-03 (RE-04): FK a HITO completa o vacía, y exactamente un hito o un servicio.
    CONSTRAINT credencial_fk_hito_completa CHECK (
        num_nulls(EstadoHito, MunicipioHito, ParroquiaHito, NombreHito) IN (0, 4)),
    CONSTRAINT credencial_hito_o_servicio CHECK (num_nonnulls(NombreHito, CodigoServicio) = 1),
    -- RR-C-07 (RE-19 a): canjeada ⟺ tiene fecha y hora de canje.
    CONSTRAINT credencial_canje_check CHECK ((Estatus = 'canjeado') = (FechaHoraCanje IS NOT NULL)),
    -- RR-C-08 (RE-19 b): el canje ocurre el mismo día programado.
    CONSTRAINT credencial_canje_mismo_dia_check CHECK (
        FechaHoraCanje IS NULL OR FechaHoraCanje::date = FechaHoraProgramada::date),
    -- RESTRICT: REQ-C-02 D, un visitante con credenciales no se elimina.
    CONSTRAINT fk_credencial_visitante FOREIGN KEY (TipoDocumento, NumeroDocumento)
        REFERENCES visitante (TipoDocumento, NumeroDocumento) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_credencial_servicio FOREIGN KEY (CodigoServicio)
        REFERENCES servicio (CodigoServicio) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_credencial_validador FOREIGN KEY (IdUsuarioValidador)
        REFERENCES usuario (IdUsuario) ON UPDATE CASCADE ON DELETE RESTRICT
);
COMMENT ON TABLE credencial IS 'C-15 · Credencial digital de acceso · Autoría: Nadibeth Buiz';