-- ============================================================================
-- RutasVenezuela · Segunda entrega · Grupo 5 · UCAB · NRC 17392
-- 07_seguridad.sql — Seguridad Integral de Base de Datos (Capas 2 y 3)
-- Autoría: Aaron Rojas (Responsable de Seguridad y Auditoría en los 3 módulos)
-- Gestor: PostgreSQL 17 (Supabase) · PL/pgSQL
-- Requiere: 00_reinicio → 06c_web_modulo_c ejecutados previamente.
-- Idempotente: puede re-ejecutarse sin romper datos ni la bitácora existente.
--
-- Contenido:
--   SECCIÓN 1 · Cierre de la API automática de Supabase (anon / authenticated / PUBLIC)
--   SECCIÓN 2 · Roles por actor + administrador + auditor + cuenta app_rutas (NOINHERIT)
--   SECCIÓN 3 · Cuentas internas (admin y auditor) y contexto de sesión (GUCs app.*)
--   SECCIÓN 4 · Bitácora de auditoría (tabla, trigger en las 46 tablas e inmutabilidad)
--   SECCIÓN 5 · Funciones seguras de entrada (login con auditoría, portada, catálogos, clave)
--   SECCIÓN 6 · Privilegios por tabla, por columna, por secuencia, por vista y por función
--   SECCIÓN 7 · Seguridad por fila (RLS) en los módulos A, B y C + vistas security_invoker
--   SECCIÓN 8 · Verificación automática al finalizar la ejecución
-- ============================================================================


-- ############################################################################
-- SECCIÓN 1 · CIERRE DE LA API AUTOMÁTICA DE SUPABASE (PostgREST)
-- Revoca todo acceso desde PUBLIC y desde los roles gestionados por Supabase
-- (anon, authenticated) sobre el esquema public y todos sus objetos.
-- La plataforma entra únicamente mediante Spring Boot usando app_rutas.
-- ############################################################################

REVOKE ALL ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC;

ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON TABLES FROM PUBLIC;
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON SEQUENCES FROM PUBLIC;
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON FUNCTIONS FROM PUBLIC;

DO $$
DECLARE
    v_rol TEXT;
BEGIN
    FOREACH v_rol IN ARRAY ARRAY['anon', 'authenticated'] LOOP
        IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_rol) THEN
            EXECUTE format('REVOKE ALL ON SCHEMA public FROM %I', v_rol);
            EXECUTE format('REVOKE ALL ON ALL TABLES IN SCHEMA public FROM %I', v_rol);
            EXECUTE format('REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM %I', v_rol);
            EXECUTE format('REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM %I', v_rol);
            EXECUTE format('ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON TABLES FROM %I', v_rol);
            EXECUTE format('ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON SEQUENCES FROM %I', v_rol);
            EXECUTE format('ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON FUNCTIONS FROM %I', v_rol);
        END IF;
    END LOOP;
END $$;


-- ############################################################################
-- SECCIÓN 2 · ROLES POR ACTOR, ADMINISTRADOR, AUDITOR Y CUENTA app_rutas
--   · 7 roles funcionales sin login (NOLOGIN):
--       rol_admin       · Mantiene catálogos (territorio, categorías, hitos, red vial, paradas)
--                         y consulta reportes y bitácora.
--       rol_visitante   · Rutas dinámicas, credenciales, recorridos, visitas, evaluaciones e incidencias.
--       rol_guia        · Su perfil y servicios, adscripción a rutas, experiencias y valida credenciales.
--       rol_comercio    · Sus servicios y experiencias; valida credenciales en su local.
--       rol_institucion · Sus funcionarios y su enlace, eventos y reportes; en hito solo EstadoOperativo.
--       rol_funcionario · Confirma, prorroga y cierra incidencias de su institución.
--       rol_auditor     · Solo lee la bitácora de auditoría. No puede cambiar ni leer nada más.
--   · 1 cuenta de aplicación con login (LOGIN NOINHERIT):
--       app_rutas       · Sin permisos propios sobre tablas; solo «se pone» el rol vía SET ROLE.
-- ############################################################################

DO $$
DECLARE
    v_rol TEXT;
    v_roles TEXT[] := ARRAY[
        'rol_admin',
        'rol_visitante',
        'rol_guia',
        'rol_comercio',
        'rol_institucion',
        'rol_funcionario',
        'rol_auditor'
    ];
BEGIN
    FOREACH v_rol IN ARRAY v_roles LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_rol) THEN
            EXECUTE format('CREATE ROLE %I NOLOGIN NOINHERIT', v_rol);
        ELSE
            EXECUTE format('ALTER ROLE %I NOLOGIN NOINHERIT', v_rol);
        END IF;
    END LOOP;

    -- Cuenta de conexión de Spring Boot (reemplazar AQUI_VA_LA_CONTRASEÑA o cambiar luego con ALTER ROLE app_rutas WITH PASSWORD '...')
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_rutas') THEN
        CREATE ROLE app_rutas LOGIN NOINHERIT PASSWORD 'AQUI_VA_LA_CONTRASEÑA';
    ELSE
        ALTER ROLE app_rutas LOGIN NOINHERIT;
    END IF;

    -- Membresía: app_rutas puede asumir cualquiera de los 7 roles vía SET ROLE,
    -- pero al ser NOINHERIT no hereda ninguno de sus permisos por defecto.
    FOREACH v_rol IN ARRAY v_roles LOOP
        EXECUTE format('GRANT %I TO app_rutas', v_rol);
        -- También se otorga al rol actual (postgres) para permitir SET ROLE durante desarrollo/pruebas.
        IF CURRENT_USER <> 'app_rutas' THEN
            BEGIN
                EXECUTE format('GRANT %I TO %I', v_rol, CURRENT_USER);
            EXCEPTION WHEN others THEN
                NULL;
            END;
        END IF;
    END LOOP;
END $$;

-- Zona horaria consistente en la cuenta de aplicación
DO $$
BEGIN
    ALTER ROLE app_rutas SET timezone TO 'America/Caracas';
EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'No se pudo fijar timezone en app_rutas (se hereda de la base).';
END $$;


-- ############################################################################
-- SECCIÓN 3 · CUENTAS INTERNAS (ADMIN / AUDITOR) Y CONTEXTO DE SESIÓN (GUCs)
-- Las 5 superclases de negocio viven en USUARIO (regla RR-C-01: exactamente un actor).
-- Para no romper RR-C-01, las cuentas internas de administración y auditoría se
-- almacenan en cuenta_sistema con el mismo estándar bcrypt (pgcrypto).
-- ############################################################################

CREATE TABLE IF NOT EXISTS cuenta_sistema (
    IdCuentaSistema SERIAL       NOT NULL,
    UsuarioSistema  VARCHAR(50)  NOT NULL,
    Nombre          VARCHAR(120) NOT NULL,
    RolSistema      VARCHAR(20)  NOT NULL
        CONSTRAINT cuenta_sistema_rol_check CHECK (RolSistema IN ('admin', 'auditor')),
    Contrasena      VARCHAR(255) NOT NULL
        CONSTRAINT cuenta_sistema_hash_check CHECK (Contrasena ~ '^\$2[aby]\$'),
    Activo          BOOLEAN      NOT NULL DEFAULT TRUE,
    CONSTRAINT cuenta_sistema_pkey PRIMARY KEY (IdCuentaSistema),
    CONSTRAINT cuenta_sistema_usuario_key UNIQUE (UsuarioSistema)
);
COMMENT ON TABLE cuenta_sistema
    IS 'Cuentas internas de plataforma (rol_admin y rol_auditor) con hash bcrypt · Autoría: Aaron Rojas';

-- Cuentas de demostración (solo se insertan si no existen)
-- Credenciales de prueba:
--   Administrador → usuario: admin   · clave: AdminRutas2026
--   Auditor       → usuario: auditor · clave: AuditorRutas2026
INSERT INTO cuenta_sistema (UsuarioSistema, Nombre, RolSistema, Contrasena)
VALUES
    ('admin',   'Administrador General RutasVenezuela', 'admin',
     extensions.crypt('AdminRutas2026', extensions.gen_salt('bf'))),
    ('auditor', 'Auditor de Seguridad RutasVenezuela',  'auditor',
     extensions.crypt('AuditorRutas2026', extensions.gen_salt('bf')))
ON CONFLICT (UsuarioSistema) DO NOTHING;

-- Funciones auxiliares para leer el contexto de sesión que inyecta Spring Boot
-- en cada conexión mediante set_config('app.*', ...).
CREATE OR REPLACE FUNCTION fn_app_id_usuario()
RETURNS INTEGER
LANGUAGE sql STABLE AS $$
    SELECT NULLIF(current_setting('app.id_usuario', true), '')::INTEGER;
$$;
COMMENT ON FUNCTION fn_app_id_usuario()
    IS 'Devuelve el IdUsuario activo en la sesión de la aplicación · Autoría: Aaron Rojas';

CREATE OR REPLACE FUNCTION fn_app_tipo_actor()
RETURNS TEXT
LANGUAGE sql STABLE AS $$
    SELECT NULLIF(current_setting('app.tipo_actor', true), '');
$$;
COMMENT ON FUNCTION fn_app_tipo_actor()
    IS 'Devuelve el tipo de actor activo en la sesión (visitante, guia, ..., admin, auditor) · Autoría: Aaron Rojas';

CREATE OR REPLACE FUNCTION fn_app_identificador()
RETURNS TEXT
LANGUAGE sql STABLE AS $$
    SELECT NULLIF(current_setting('app.identificador', true), '');
$$;
COMMENT ON FUNCTION fn_app_identificador()
    IS 'Devuelve el identificador natural del usuario activo (cédula, RIF, RTN/licencia) · Autoría: Aaron Rojas';

-- Auxiliares SECURITY DEFINER para políticas RLS sin recursión entre tablas
CREATE OR REPLACE FUNCTION fn_rls_rif_institucion_actual()
RETURNS VARCHAR
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
    SELECT COALESCE(
        (SELECT i.RIFInstitucion FROM institucion i WHERE i.IdUsuario = fn_app_id_usuario()),
        (SELECT f.RIFInstitucion FROM funcionario f WHERE f.IdUsuario = fn_app_id_usuario())
    );
$$;
COMMENT ON FUNCTION fn_rls_rif_institucion_actual()
    IS 'Auxiliar RLS: RIF de la institución del usuario activo (institución o funcionario) · Autoría: Aaron Rojas';

CREATE OR REPLACE FUNCTION fn_rls_cedula_funcionario_actual()
RETURNS VARCHAR
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
    SELECT f.CedulaFuncionario FROM funcionario f WHERE f.IdUsuario = fn_app_id_usuario();
$$;
COMMENT ON FUNCTION fn_rls_cedula_funcionario_actual()
    IS 'Auxiliar RLS: cédula del funcionario activo · Autoría: Aaron Rojas';

CREATE OR REPLACE FUNCTION fn_rls_doc_visitante_actual(OUT p_tipo VARCHAR, OUT p_numero VARCHAR)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
    SELECT v.TipoDocumento, v.NumeroDocumento FROM visitante v WHERE v.IdUsuario = fn_app_id_usuario();
$$;
COMMENT ON FUNCTION fn_rls_doc_visitante_actual()
    IS 'Auxiliar RLS: documento (tipo, número) del visitante activo · Autoría: Aaron Rojas';

CREATE OR REPLACE FUNCTION fn_rls_es_visitante_actual(p_tipo VARCHAR, p_numero VARCHAR)
RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
    SELECT EXISTS (
        SELECT 1 FROM visitante v
         WHERE v.IdUsuario = fn_app_id_usuario()
           AND v.TipoDocumento = p_tipo
           AND v.NumeroDocumento = p_numero
    );
$$;
COMMENT ON FUNCTION fn_rls_es_visitante_actual(VARCHAR, VARCHAR)
    IS 'Auxiliar RLS: verifica si (TipoDocumento, NumeroDocumento) corresponde al visitante activo · Autoría: Aaron Rojas';

CREATE OR REPLACE FUNCTION fn_rls_es_guia_actual(p_rtn VARCHAR, p_licencia VARCHAR)
RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
    SELECT EXISTS (
        SELECT 1 FROM guia g
         WHERE g.IdUsuario = fn_app_id_usuario()
           AND g.NumeroRTN = p_rtn
           AND g.CodigoLicencia = p_licencia
    );
$$;
COMMENT ON FUNCTION fn_rls_es_guia_actual(VARCHAR, VARCHAR)
    IS 'Auxiliar RLS: verifica si (NumeroRTN, CodigoLicencia) corresponde al guía activo · Autoría: Aaron Rojas';

CREATE OR REPLACE FUNCTION fn_rls_es_comercio_actual(p_rif VARCHAR)
RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
    SELECT EXISTS (
        SELECT 1 FROM comercio c
         WHERE c.IdUsuario = fn_app_id_usuario()
           AND c.RIFComercio = p_rif
    );
$$;
COMMENT ON FUNCTION fn_rls_es_comercio_actual(VARCHAR)
    IS 'Auxiliar RLS: verifica si RIFComercio corresponde al comercio activo · Autoría: Aaron Rojas';

CREATE OR REPLACE FUNCTION fn_rls_ruta_es_del_visitante_actual(p_estado VARCHAR, p_municipio VARCHAR, p_ruta VARCHAR)
RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
    SELECT EXISTS (
        SELECT 1
          FROM ruta_dinamica rd
          JOIN visitante v ON (v.TipoDocumento, v.NumeroDocumento) = (rd.TipoDocumento, rd.NumeroDocumento)
         WHERE (rd.NombreEstado, rd.NombreMunicipio, rd.NombreRuta) = (p_estado, p_municipio, p_ruta)
           AND v.IdUsuario = fn_app_id_usuario()
    );
$$;
COMMENT ON FUNCTION fn_rls_ruta_es_del_visitante_actual(VARCHAR, VARCHAR, VARCHAR)
    IS 'Auxiliar RLS: verifica si una ruta dinámica pertenece al visitante activo · Autoría: Aaron Rojas';

CREATE OR REPLACE FUNCTION fn_rls_ruta_visible_visitante(p_estado VARCHAR, p_municipio VARCHAR, p_ruta VARCHAR)
RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
    -- Visible si NO es una ruta dinámica de otro visitante (incluye rutas fijas,
    -- rutas dinámicas propias y una ruta recién insertada antes de su fila en ruta_dinamica).
    SELECT NOT EXISTS (
        SELECT 1
          FROM ruta_dinamica rd
         WHERE (rd.NombreEstado, rd.NombreMunicipio, rd.NombreRuta) = (p_estado, p_municipio, p_ruta)
           AND NOT EXISTS (
               SELECT 1 FROM visitante v
                WHERE (v.TipoDocumento, v.NumeroDocumento) = (rd.TipoDocumento, rd.NumeroDocumento)
                  AND v.IdUsuario = fn_app_id_usuario()
           )
    );
$$;
COMMENT ON FUNCTION fn_rls_ruta_visible_visitante(VARCHAR, VARCHAR, VARCHAR)
    IS 'Auxiliar RLS: determina si una ruta es visible para el visitante activo · Autoría: Aaron Rojas';

CREATE OR REPLACE FUNCTION fn_rls_experiencia_es_propia(p_titulo VARCHAR, p_fecha DATE)
RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
    SELECT EXISTS (
        SELECT 1 FROM experiencia x
         WHERE (x.Titulo, x.FechaActivacion) = (p_titulo, p_fecha)
           AND (
               fn_rls_es_comercio_actual(x.RIFComercio)
               OR fn_rls_es_guia_actual(x.NumeroRTN, x.CodigoLicencia)
           )
    );
$$;
COMMENT ON FUNCTION fn_rls_experiencia_es_propia(VARCHAR, DATE)
    IS 'Auxiliar RLS: verifica si una experiencia pertenece al comercio o guía activo · Autoría: Aaron Rojas';

CREATE OR REPLACE FUNCTION fn_rls_visitante_de_validador(p_tipo VARCHAR, p_numero VARCHAR)
RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
    SELECT EXISTS (
        SELECT 1 FROM credencial c
         WHERE (c.TipoDocumento, c.NumeroDocumento) = (p_tipo, p_numero)
           AND (
               c.IdUsuarioValidador = fn_app_id_usuario()
               OR EXISTS (
                   SELECT 1 FROM servicio s
                    WHERE s.CodigoServicio = c.CodigoServicio
                      AND s.IdUsuarioOferente = fn_app_id_usuario()
               )
           )
    );
$$;
COMMENT ON FUNCTION fn_rls_visitante_de_validador(VARCHAR, VARCHAR)
    IS 'Auxiliar RLS: verifica si un visitante tiene credenciales asignadas al validador activo · Autoría: Aaron Rojas';

CREATE OR REPLACE FUNCTION fn_rls_es_funcionario_misma_institucion(p_cedula VARCHAR)
RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
    SELECT EXISTS (
        SELECT 1 FROM funcionario f
         WHERE f.CedulaFuncionario = p_cedula
           AND f.RIFInstitucion = fn_rls_rif_institucion_actual()
    );
$$;
COMMENT ON FUNCTION fn_rls_es_funcionario_misma_institucion(VARCHAR)
    IS 'Auxiliar RLS: verifica si un funcionario pertenece a la misma institución que el usuario activo · Autoría: Aaron Rojas';

CREATE OR REPLACE FUNCTION fn_rls_servicio_es_propio(p_codigo VARCHAR)
RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
    SELECT EXISTS (
        SELECT 1 FROM servicio s
         WHERE s.CodigoServicio = p_codigo
           AND s.IdUsuarioOferente = fn_app_id_usuario()
    );
$$;
COMMENT ON FUNCTION fn_rls_servicio_es_propio(VARCHAR)
    IS 'Auxiliar RLS: verifica si un servicio pertenece al oferente activo · Autoría: Aaron Rojas';

CREATE OR REPLACE FUNCTION fn_rls_gestiona_incidencia_actual(p_numero INTEGER)
RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
    SELECT EXISTS (
        SELECT 1 FROM gestiona g
         WHERE g.NumeroReporte = p_numero
           AND g.CedulaFuncionario = fn_rls_cedula_funcionario_actual()
           AND g.FechaHoraCierre IS NULL
    );
$$;
COMMENT ON FUNCTION fn_rls_gestiona_incidencia_actual(INTEGER)
    IS 'Auxiliar RLS: verifica si el funcionario activo tiene abierta la gestión de la incidencia · Autoría: Aaron Rojas';

CREATE OR REPLACE FUNCTION fn_rls_incidencia_de_institucion(p_numero INTEGER)
RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
    SELECT EXISTS (
        SELECT 1
          FROM gestiona g
          JOIN funcionario f ON f.CedulaFuncionario = g.CedulaFuncionario
         WHERE g.NumeroReporte = p_numero
           AND f.RIFInstitucion = fn_rls_rif_institucion_actual()
    );
$$;
COMMENT ON FUNCTION fn_rls_incidencia_de_institucion(INTEGER)
    IS 'Auxiliar RLS: verifica si una incidencia es gestionada por la institución del funcionario activo · Autoría: Aaron Rojas';


-- ############################################################################
-- SECCIÓN 4 · BITÁCORA DE AUDITORÍA (CAPA 3)
--   · Registra cada INSERT, UPDATE y DELETE de las 46 tablas del modelo.
--   · Registra cada intento de inicio de sesión (LOGIN_OK y LOGIN_FALLIDO).
--   · Guarda quién, cuándo, rol, IP y estado antes/después en JSONB (sanitizando
--     contraseñas y cuentas bancarias para no filtrar secretos en la bitácora).
--   · Inmutable: ningún rol (ni siquiera el dueño) puede modificar, borrar o
--     truncar registros de la bitácora.
-- ############################################################################

CREATE TABLE IF NOT EXISTS bitacora_auditoria (
    IdBitacora    BIGSERIAL    NOT NULL,
    FechaHora     TIMESTAMP    NOT NULL DEFAULT LOCALTIMESTAMP,
    Modulo        VARCHAR(20)  NOT NULL,
    TablaAfectada VARCHAR(60)  NOT NULL,
    Operacion     VARCHAR(20)  NOT NULL
        CONSTRAINT bitacora_operacion_check CHECK (
            Operacion IN ('INSERT', 'UPDATE', 'DELETE', 'LOGIN_OK', 'LOGIN_FALLIDO')
        ),
    IdUsuarioApp  INTEGER      NULL,
    TipoActor     VARCHAR(20)  NULL,
    Identificador VARCHAR(120) NULL,
    RolBD         VARCHAR(50)  NOT NULL DEFAULT CURRENT_USER,
    UsuarioBD     VARCHAR(50)  NOT NULL DEFAULT SESSION_USER,
    IpCliente     VARCHAR(45)  NULL,
    ClaveRegistro TEXT         NULL,
    DatosAntes    JSONB        NULL,
    DatosDespues  JSONB        NULL,
    Detalle       TEXT         NULL,
    CONSTRAINT bitacora_auditoria_pkey PRIMARY KEY (IdBitacora)
);
COMMENT ON TABLE bitacora_auditoria
    IS 'Capa 3 · Bitácora inmutable de auditoría (46 tablas + logins) · Autoría: Aaron Rojas';

CREATE INDEX IF NOT EXISTS idx_bitacora_fecha     ON bitacora_auditoria (FechaHora DESC);
CREATE INDEX IF NOT EXISTS idx_bitacora_tabla     ON bitacora_auditoria (TablaAfectada);
CREATE INDEX IF NOT EXISTS idx_bitacora_operacion ON bitacora_auditoria (Operacion);
CREATE INDEX IF NOT EXISTS idx_bitacora_actor     ON bitacora_auditoria (TipoActor);
CREATE INDEX IF NOT EXISTS idx_bitacora_modulo    ON bitacora_auditoria (Modulo);

-- Clasificador de tabla → módulo para facilitar el filtrado en pantalla
CREATE OR REPLACE FUNCTION fn_modulo_de_tabla(p_tabla TEXT)
RETURNS VARCHAR
LANGUAGE sql IMMUTABLE AS $$
    SELECT CASE lower(p_tabla)
        WHEN 'estado'                    THEN 'Módulo A'
        WHEN 'municipio'                 THEN 'Módulo A'
        WHEN 'parroquia'                 THEN 'Módulo A'
        WHEN 'hito'                      THEN 'Módulo A'
        WHEN 'hito_horario_visita'       THEN 'Módulo A'
        WHEN 'categoria'                 THEN 'Módulo A'
        WHEN 'clasifica_hito'            THEN 'Módulo A'
        WHEN 'evento'                    THEN 'Módulo A'
        WHEN 'se_celebra_en'             THEN 'Módulo A'
        WHEN 'anclaje_ra'                THEN 'Módulo A'
        WHEN 'recorrido'                 THEN 'Módulo A'
        WHEN 'visita'                    THEN 'Módulo A'
        WHEN 'evaluacion'                THEN 'Módulo A'
        WHEN 'ruta'                      THEN 'Módulo B'
        WHEN 'ruta_fija'                 THEN 'Módulo B'
        WHEN 'ruta_dinamica'             THEN 'Módulo B'
        WHEN 'ruta_dinamica_preferencia' THEN 'Módulo B'
        WHEN 'clasifica_ruta'            THEN 'Módulo B'
        WHEN 'etapa'                     THEN 'Módulo B'
        WHEN 'via'                       THEN 'Módulo B'
        WHEN 'tramo'                     THEN 'Módulo B'
        WHEN 'tramo_modo_permitido'      THEN 'Módulo B'
        WHEN 'transita'                  THEN 'Módulo B'
        WHEN 'nodo_vial'                 THEN 'Módulo B'
        WHEN 'parada'                    THEN 'Módulo B'
        WHEN 'asociada_a'                THEN 'Módulo B'
        WHEN 'cercana_a'                 THEN 'Módulo B'
        WHEN 'incidencia'                THEN 'Módulo B'
        WHEN 'prorroga'                  THEN 'Módulo B'
        WHEN 'gestiona'                  THEN 'Módulo B'
        WHEN 'notificacion'              THEN 'Módulo B'
        WHEN 'usuario'                   THEN 'Módulo C'
        WHEN 'visitante'                 THEN 'Módulo C'
        WHEN 'visitante_accesibilidad'   THEN 'Módulo C'
        WHEN 'guia'                      THEN 'Módulo C'
        WHEN 'guia_idioma'               THEN 'Módulo C'
        WHEN 'guia_especialidad'         THEN 'Módulo C'
        WHEN 'adscrito_a'                THEN 'Módulo C'
        WHEN 'comercio'                  THEN 'Módulo C'
        WHEN 'institucion'               THEN 'Módulo C'
        WHEN 'funcionario'               THEN 'Módulo C'
        WHEN 'servicio'                  THEN 'Módulo C'
        WHEN 'experiencia'               THEN 'Módulo C'
        WHEN 'incluye_hito'              THEN 'Módulo C'
        WHEN 'incluye_servicio'          THEN 'Módulo C'
        WHEN 'credencial'                THEN 'Módulo C'
        ELSE 'Seguridad'
    END;
$$;
COMMENT ON FUNCTION fn_modulo_de_tabla(TEXT)
    IS 'Mapea el nombre de tabla a su módulo (A, B, C o Seguridad) · Autoría: Aaron Rojas';

-- Sanitizador de JSONB: evita guardar hashes de contraseña o cuentas bancarias completas en bitácora
CREATE OR REPLACE FUNCTION fn_sanitizar_json_auditoria(p_tabla TEXT, p_datos JSONB)
RETURNS JSONB
LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE
    v_cuenta TEXT;
BEGIN
    IF p_datos IS NULL THEN
        RETURN NULL;
    END IF;
    IF p_tabla IN ('usuario', 'cuenta_sistema') AND p_datos ? 'contrasena' THEN
        p_datos := jsonb_set(p_datos, '{contrasena}', '"***CIFRADA***"'::jsonb);
    END IF;
    IF p_tabla = 'comercio' AND p_datos ? 'cuentabancaria' THEN
        v_cuenta := p_datos ->> 'cuentabancaria';
        IF v_cuenta IS NOT NULL AND length(v_cuenta) >= 4 THEN
            p_datos := jsonb_set(p_datos, '{cuentabancaria}', to_jsonb('****************' || right(v_cuenta, 4)));
        END IF;
    END IF;
    RETURN p_datos;
END;
$$;
COMMENT ON FUNCTION fn_sanitizar_json_auditoria(TEXT, JSONB)
    IS 'Oculta contraseñas y enmascara cuentas bancarias en JSONB de bitácora · Autoría: Aaron Rojas';

-- Función trigger universal de auditoría para las 46 tablas
CREATE OR REPLACE FUNCTION fn_auditar_cambios()
RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE
    v_antes   JSONB;
    v_despues JSONB;
    v_clave   TEXT;
    v_id_app  INTEGER;
    v_actor   TEXT;
    v_ident   TEXT;
    v_rol_bd  TEXT;
    v_ip      TEXT;
    v_ref     JSONB;
BEGIN
    IF TG_OP = 'INSERT' THEN
        v_antes   := NULL;
        v_despues := fn_sanitizar_json_auditoria(TG_TABLE_NAME, to_jsonb(NEW));
        v_ref     := v_despues;
    ELSIF TG_OP = 'UPDATE' THEN
        v_antes   := fn_sanitizar_json_auditoria(TG_TABLE_NAME, to_jsonb(OLD));
        v_despues := fn_sanitizar_json_auditoria(TG_TABLE_NAME, to_jsonb(NEW));
        -- Si no cambió ningún dato efectivo, se omite ruido redundante
        IF v_antes = v_despues THEN
            RETURN NEW;
        END IF;
        v_ref := v_despues;
    ELSIF TG_OP = 'DELETE' THEN
        v_antes   := fn_sanitizar_json_auditoria(TG_TABLE_NAME, to_jsonb(OLD));
        v_despues := NULL;
        v_ref     := v_antes;
    END IF;

    -- Clave legible del registro afectado
    v_clave := COALESCE(
        v_ref ->> 'codigocredencial',
        v_ref ->> 'numeroreporte',
        v_ref ->> 'idnotificacion',
        v_ref ->> 'codigoevaluacion',
        v_ref ->> 'codigoservicio',
        v_ref ->> 'codigoevento',
        v_ref ->> 'codigoparada',
        v_ref ->> 'codigonodo',
        CASE WHEN v_ref ? 'codigovia' AND v_ref ? 'numerotramo'
             THEN (v_ref ->> 'codigovia') || ' #' || (v_ref ->> 'numerotramo') END,
        v_ref ->> 'codigovia',
        v_ref ->> 'rifcomercio',
        v_ref ->> 'rifinstitucion',
        v_ref ->> 'cedulafuncionario',
        CASE WHEN v_ref ? 'numerortn' AND v_ref ? 'codigolicencia'
             THEN (v_ref ->> 'numerortn') || ' / ' || (v_ref ->> 'codigolicencia') END,
        CASE WHEN v_ref ? 'tipodocumento' AND v_ref ? 'numerodocumento'
             THEN (v_ref ->> 'tipodocumento') || ' ' || (v_ref ->> 'numerodocumento') END,
        CASE WHEN v_ref ? 'titulo' AND v_ref ? 'fechaactivacion'
             THEN (v_ref ->> 'titulo') || ' (' || (v_ref ->> 'fechaactivacion') || ')' END,
        v_ref ->> 'nombreruta',
        v_ref ->> 'nombrehito',
        v_ref ->> 'nombrecategoria',
        v_ref ->> 'nombreparroquia',
        v_ref ->> 'nombremunicipio',
        v_ref ->> 'nombreestado',
        v_ref ->> 'idusuario',
        left(v_ref::text, 120)
    );

    v_id_app := NULLIF(current_setting('app.id_usuario', true), '')::INTEGER;
    v_actor  := COALESCE(NULLIF(current_setting('app.tipo_actor', true), ''), 'sistema');
    v_ident  := COALESCE(NULLIF(current_setting('app.identificador', true), ''), SESSION_USER);
    v_rol_bd := COALESCE(NULLIF(current_setting('app.rol_bd', true), ''), CURRENT_USER);
    v_ip     := NULLIF(current_setting('app.ip_cliente', true), '');

    INSERT INTO bitacora_auditoria (
        FechaHora, Modulo, TablaAfectada, Operacion,
        IdUsuarioApp, TipoActor, Identificador, RolBD, UsuarioBD, IpCliente,
        ClaveRegistro, DatosAntes, DatosDespues, Detalle
    ) VALUES (
        LOCALTIMESTAMP, fn_modulo_de_tabla(TG_TABLE_NAME), TG_TABLE_NAME, TG_OP,
        v_id_app, v_actor, v_ident, v_rol_bd, SESSION_USER, v_ip,
        v_clave, v_antes, v_despues,
        TG_OP || ' en ' || TG_TABLE_NAME || COALESCE(' [' || v_clave || ']', '')
    );

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION fn_auditar_cambios()
    IS 'Trigger universal de auditoría (INSERT/UPDATE/DELETE) para las 46 tablas · Autoría: Aaron Rojas';

-- Trigger de inmutabilidad: NADIE puede UPDATE, DELETE ni TRUNCATE sobre bitacora_auditoria
CREATE OR REPLACE FUNCTION fn_bitacora_inmutable()
RETURNS TRIGGER
LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'SEGURIDAD (Capa 3): la bitácora de auditoría es inmutable; no se permite % sobre sus registros.', TG_OP;
END;
$$;
COMMENT ON FUNCTION fn_bitacora_inmutable()
    IS 'Impide modificar, borrar o truncar la bitácora de auditoría · Autoría: Aaron Rojas';

DROP TRIGGER IF EXISTS trg_bitacora_inmutable_fila ON bitacora_auditoria;
CREATE TRIGGER trg_bitacora_inmutable_fila
    BEFORE UPDATE OR DELETE ON bitacora_auditoria
    FOR EACH ROW EXECUTE FUNCTION fn_bitacora_inmutable();

DROP TRIGGER IF EXISTS trg_bitacora_inmutable_truncate ON bitacora_auditoria;
CREATE TRIGGER trg_bitacora_inmutable_truncate
    BEFORE TRUNCATE ON bitacora_auditoria
    FOR EACH STATEMENT EXECUTE FUNCTION fn_bitacora_inmutable();

-- Instalación automática del trigger de auditoría en TODAS las 46 tablas del proyecto
DO $$
DECLARE
    v_tabla TEXT;
    v_tablas TEXT[] := ARRAY[
        -- Módulo A (13 tablas)
        'estado', 'municipio', 'parroquia', 'hito', 'hito_horario_visita',
        'categoria', 'clasifica_hito', 'evento', 'se_celebra_en', 'anclaje_ra',
        'recorrido', 'visita', 'evaluacion',
        -- Módulo B (18 tablas)
        'ruta', 'ruta_fija', 'ruta_dinamica', 'ruta_dinamica_preferencia',
        'clasifica_ruta', 'etapa', 'via', 'tramo', 'tramo_modo_permitido',
        'transita', 'nodo_vial', 'parada', 'asociada_a', 'cercana_a',
        'incidencia', 'prorroga', 'gestiona', 'notificacion',
        -- Módulo C (15 tablas)
        'usuario', 'visitante', 'visitante_accesibilidad', 'guia', 'guia_idioma',
        'guia_especialidad', 'adscrito_a', 'comercio', 'institucion', 'funcionario',
        'servicio', 'experiencia', 'incluye_hito', 'incluye_servicio', 'credencial'
    ];
BEGIN
    FOREACH v_tabla IN ARRAY v_tablas LOOP
        EXECUTE format('DROP TRIGGER IF EXISTS trg_auditoria ON %I', v_tabla);
        EXECUTE format(
            'CREATE TRIGGER trg_auditoria AFTER INSERT OR UPDATE OR DELETE ON %I FOR EACH ROW EXECUTE FUNCTION fn_auditar_cambios()',
            v_tabla
        );
    END LOOP;
END $$;

-- Vista de lectura amigable de la bitácora para administrador y auditor
CREATE OR REPLACE VIEW v_bitacora_auditoria AS
SELECT b.IdBitacora,
       b.FechaHora,
       b.Modulo,
       b.TablaAfectada,
       b.Operacion,
       b.IdUsuarioApp,
       b.TipoActor,
       b.Identificador,
       b.RolBD,
       b.UsuarioBD,
       b.IpCliente,
       b.ClaveRegistro,
       b.DatosAntes,
       b.DatosDespues,
       b.Detalle
  FROM bitacora_auditoria b
 ORDER BY b.FechaHora DESC, b.IdBitacora DESC;
COMMENT ON VIEW v_bitacora_auditoria
    IS 'Capa 3 · Consulta de bitácora de auditoría para rol_admin y rol_auditor · Autoría: Aaron Rojas';


-- ############################################################################
-- SECCIÓN 5 · FUNCIONES SEGURAS DE ENTRADA Y APOYO (SECURITY DEFINER)
-- Permiten que app_rutas (sin privilegios sobre tablas) ejecute:
--   1. Login con auditoría (fn_login_sistema) delegando bcrypt a fn_autenticar (04c)
--      para los 5 actores y a cuenta_sistema para admin/auditor.
--   2. Cifras de portada y catálogos públicos de registro antes de iniciar sesión.
--   3. Registro de nuevos actores antes de iniciar sesión (delegando en 04c/06c).
--   4. Cambio de contraseña seguro validando dueño.
-- ############################################################################

-- 5.1 Login unificado con verificación bcrypt en BD y registro obligatorio en bitácora
CREATE OR REPLACE FUNCTION fn_login_sistema(
    p_tipo_actor TEXT,
    p_clave      TEXT,
    p_id1        TEXT,
    p_id2        TEXT DEFAULT NULL,
    p_ip         TEXT DEFAULT NULL
)
RETURNS TABLE (
    Exito         BOOLEAN,
    IdUsuario     INTEGER,
    TipoActor     TEXT,
    RolBD         TEXT,
    Identificador TEXT,
    Nombre        TEXT
)
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE
    v_tipo     TEXT := lower(trim(coalesce(p_tipo_actor, '')));
    v_id1      TEXT := trim(coalesce(p_id1, ''));
    v_id2      TEXT := NULLIF(trim(coalesce(p_id2, '')), '');
    v_ident    TEXT;
    v_id       INTEGER;
    v_nombre   TEXT;
    v_rol_bd   TEXT;
    v_cuenta   cuenta_sistema%ROWTYPE;
BEGIN
    v_ident := CASE
        WHEN v_id2 IS NOT NULL THEN v_id1 || ' / ' || v_id2
        ELSE v_id1
    END;

    IF v_tipo IN ('visitante', 'guia', 'comercio', 'institucion', 'funcionario') THEN
        -- Delega verificación bcrypt a fn_autenticar (Nadibeth Buiz, 04c)
        v_id := fn_autenticar(v_tipo, p_clave, v_id1, v_id2);
        IF v_id IS NOT NULL THEN
            v_rol_bd := 'rol_' || v_tipo;
            SELECT u.Identificador, u.Nombre
              INTO v_ident, v_nombre
              FROM v_usuario_actor u
             WHERE u.IdUsuario = v_id;

            INSERT INTO bitacora_auditoria (
                FechaHora, Modulo, TablaAfectada, Operacion,
                IdUsuarioApp, TipoActor, Identificador, RolBD, UsuarioBD, IpCliente,
                ClaveRegistro, DatosDespues, Detalle
            ) VALUES (
                LOCALTIMESTAMP, 'Seguridad', 'autenticacion', 'LOGIN_OK',
                v_id, v_tipo, v_ident, v_rol_bd, SESSION_USER, p_ip,
                v_ident,
                jsonb_build_object('tipoActor', v_tipo, 'identificador', v_ident, 'rolBd', v_rol_bd),
                'Inicio de sesión exitoso (' || v_tipo || ')'
            );

            RETURN QUERY SELECT TRUE, v_id, v_tipo, v_rol_bd, v_ident, v_nombre;
            RETURN;
        END IF;

    ELSIF v_tipo IN ('admin', 'auditor') THEN
        SELECT * INTO v_cuenta
          FROM cuenta_sistema cs
         WHERE lower(cs.UsuarioSistema) = lower(v_id1)
           AND cs.RolSistema = v_tipo
           AND cs.Activo = TRUE;

        IF FOUND AND v_cuenta.Contrasena = extensions.crypt(p_clave, v_cuenta.Contrasena) THEN
            v_rol_bd := 'rol_' || v_tipo;
            INSERT INTO bitacora_auditoria (
                FechaHora, Modulo, TablaAfectada, Operacion,
                IdUsuarioApp, TipoActor, Identificador, RolBD, UsuarioBD, IpCliente,
                ClaveRegistro, DatosDespues, Detalle
            ) VALUES (
                LOCALTIMESTAMP, 'Seguridad', 'autenticacion', 'LOGIN_OK',
                v_cuenta.IdCuentaSistema, v_tipo, v_cuenta.UsuarioSistema, v_rol_bd, SESSION_USER, p_ip,
                v_cuenta.UsuarioSistema,
                jsonb_build_object('tipoActor', v_tipo, 'usuario', v_cuenta.UsuarioSistema, 'rolBd', v_rol_bd),
                'Inicio de sesión interno exitoso (' || v_tipo || ')'
            );

            RETURN QUERY SELECT TRUE, v_cuenta.IdCuentaSistema, v_tipo, v_rol_bd,
                                v_cuenta.UsuarioSistema::TEXT, v_cuenta.Nombre::TEXT;
            RETURN;
        END IF;
    END IF;

    -- Intento fallido (sin revelar si falló el identificador o la contraseña)
    INSERT INTO bitacora_auditoria (
        FechaHora, Modulo, TablaAfectada, Operacion,
        IdUsuarioApp, TipoActor, Identificador, RolBD, UsuarioBD, IpCliente,
        ClaveRegistro, DatosDespues, Detalle
    ) VALUES (
        LOCALTIMESTAMP, 'Seguridad', 'autenticacion', 'LOGIN_FALLIDO',
        NULL, NULLIF(v_tipo, ''), NULLIF(v_ident, ''), 'app_rutas', SESSION_USER, p_ip,
        NULLIF(v_ident, ''),
        jsonb_build_object('tipoActor', v_tipo, 'identificador', v_ident),
        'Intento de inicio de sesión fallido (' || coalesce(NULLIF(v_tipo, ''), 'desconocido') || ')'
    );

    RETURN QUERY SELECT FALSE, NULL::INTEGER, NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT;
END;
$$;
COMMENT ON FUNCTION fn_login_sistema(TEXT, TEXT, TEXT, TEXT, TEXT)
    IS 'Capa 1/3 · Login bcrypt (actores + admin/auditor) con auditoría de éxitos y fallos · Autoría: Aaron Rojas';

-- 5.2 Estadísticas públicas de portada (M-01) sin exponer tablas a app_rutas
CREATE OR REPLACE FUNCTION fn_publico_estadisticas()
RETURNS TABLE (
    Hitos        BIGINT,
    Rutas        BIGINT,
    Estados      BIGINT,
    Guias        BIGINT,
    Experiencias BIGINT
)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
    SELECT (SELECT count(*) FROM hito),
           (SELECT count(*) FROM ruta),
           (SELECT count(*) FROM estado),
           (SELECT count(*) FROM guia),
           (SELECT count(*) FROM experiencia
             WHERE CURRENT_DATE BETWEEN FechaActivacion AND FechaVencimiento);
$$;
COMMENT ON FUNCTION fn_publico_estadisticas()
    IS 'Cifras públicas de portada M-01 para app_rutas sin privilegios de tabla · Autoría: Aaron Rojas';

-- 5.3 Catálogos públicos para registro de actores (M-02) sin exponer tablas a app_rutas
CREATE OR REPLACE FUNCTION fn_publico_catalogos()
RETURNS JSONB
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
    SELECT jsonb_build_object(
        'territorio', COALESCE((
            SELECT jsonb_object_agg(e.NombreEstado, e.municipios)
              FROM (
                  SELECT NombreEstado, jsonb_agg(NombreMunicipio ORDER BY NombreMunicipio) AS municipios
                    FROM municipio
                   GROUP BY NombreEstado
              ) e
        ), '{}'::jsonb),
        'idiomas', COALESCE((
            SELECT jsonb_agg(x ORDER BY x)
              FROM (SELECT DISTINCT Idioma AS x FROM guia_idioma
                    UNION
                    SELECT DISTINCT IdiomaNativo AS x FROM visitante) t
        ), '[]'::jsonb),
        'especialidades', COALESCE((
            SELECT jsonb_agg(DISTINCT Especialidad ORDER BY Especialidad) FROM guia_especialidad
        ), '[]'::jsonb),
        'acreditaciones', COALESCE((
            SELECT jsonb_agg(DISTINCT Acreditacion ORDER BY Acreditacion) FROM guia
        ), '[]'::jsonb),
        'categorias', COALESCE((
            SELECT jsonb_agg(DISTINCT CategoriaComercial ORDER BY CategoriaComercial) FROM comercio
        ), '[]'::jsonb),
        'tipologias', COALESCE((
            SELECT jsonb_agg(DISTINCT Tipologia ORDER BY Tipologia) FROM servicio
        ), '[]'::jsonb),
        'paises', COALESCE((
            SELECT jsonb_agg(DISTINCT PaisOrigen ORDER BY PaisOrigen) FROM visitante
        ), '[]'::jsonb),
        'niveles', '["nacional","estadal","municipal","parroquial"]'::jsonb,
        'gruposSanguineos', '["A+","A-","B+","B-","AB+","AB-","O+","O-"]'::jsonb
    );
$$;
COMMENT ON FUNCTION fn_publico_catalogos()
    IS 'Catálogos públicos para formularios M-02 sin exponer tablas a app_rutas · Autoría: Aaron Rojas';

-- 5.4 Envoltorios seguros de auto-registro (M-02) para app_rutas antes de iniciar sesión
-- Delegan en las funciones de Nadibeth (04c / 06c) y devuelven el perfil recién creado.
CREATE OR REPLACE FUNCTION fn_publico_registrar_visitante(
    p_tipo_documento TEXT, p_numero_documento TEXT, p_nombres TEXT, p_apellidos TEXT,
    p_pais_origen TEXT, p_idioma_nativo TEXT, p_telefono_emergencia TEXT,
    p_grupo_sanguineo TEXT, p_accesibilidad TEXT[], p_clave TEXT
)
RETURNS TABLE (IdUsuario INTEGER, TipoActor TEXT, Identificador TEXT, Nombre TEXT)
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE
    v_id INTEGER;
    v_esp TEXT;
BEGIN
    v_id := fn_registrar_visitante(
        p_tipo_documento, p_numero_documento, p_nombres, p_apellidos,
        p_pais_origen, p_idioma_nativo, p_telefono_emergencia, p_grupo_sanguineo, p_clave
    );
    IF p_accesibilidad IS NOT NULL THEN
        FOREACH v_esp IN ARRAY p_accesibilidad LOOP
            IF trim(coalesce(v_esp, '')) <> '' THEN
                INSERT INTO visitante_accesibilidad (TipoDocumento, NumeroDocumento, Especificacion)
                VALUES (p_tipo_documento, p_numero_documento, trim(v_esp))
                ON CONFLICT DO NOTHING;
            END IF;
        END LOOP;
    END IF;
    SET CONSTRAINTS ALL IMMEDIATE;
    RETURN QUERY SELECT u.IdUsuario, u.TipoActor::TEXT, u.Identificador::TEXT, u.Nombre::TEXT
                   FROM v_usuario_actor u WHERE u.IdUsuario = v_id;
END;
$$;

CREATE OR REPLACE FUNCTION fn_publico_registrar_guia(
    p_rtn TEXT, p_licencia TEXT, p_nombres TEXT, p_apellidos TEXT, p_acreditacion TEXT,
    p_anios INTEGER, p_tarifa NUMERIC, p_estado TEXT, p_municipio TEXT,
    p_idiomas TEXT[], p_especialidades TEXT[], p_clave TEXT
)
RETURNS TABLE (IdUsuario INTEGER, TipoActor TEXT, Identificador TEXT, Nombre TEXT)
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE v_id INTEGER;
BEGIN
    v_id := fn_registrar_guia(
        p_rtn, p_licencia, p_nombres, p_apellidos, p_acreditacion,
        p_anios, p_tarifa, p_estado, p_municipio, p_idiomas, p_especialidades, p_clave
    );
    SET CONSTRAINTS ALL IMMEDIATE;
    RETURN QUERY SELECT u.IdUsuario, u.TipoActor::TEXT, u.Identificador::TEXT, u.Nombre::TEXT
                   FROM v_usuario_actor u WHERE u.IdUsuario = v_id;
END;
$$;

CREATE OR REPLACE FUNCTION fn_publico_registrar_comercio(
    p_rif TEXT, p_razon_social TEXT, p_categoria TEXT, p_aforo INTEGER, p_permiso TEXT,
    p_cuenta TEXT, p_abre TIME, p_cierra TIME, p_clave TEXT
)
RETURNS TABLE (IdUsuario INTEGER, TipoActor TEXT, Identificador TEXT, Nombre TEXT)
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE v_id INTEGER;
BEGIN
    v_id := fn_registrar_comercio(
        p_rif, p_razon_social, p_categoria, p_aforo, p_permiso, p_cuenta, p_abre, p_cierra, p_clave
    );
    SET CONSTRAINTS ALL IMMEDIATE;
    RETURN QUERY SELECT u.IdUsuario, u.TipoActor::TEXT, u.Identificador::TEXT, u.Nombre::TEXT
                   FROM v_usuario_actor u WHERE u.IdUsuario = v_id;
END;
$$;

CREATE OR REPLACE FUNCTION fn_publico_registrar_institucion(
    p_rif TEXT, p_denominacion TEXT, p_nivel TEXT, p_decreto TEXT, p_clave_institucion TEXT,
    p_cedula_enlace TEXT, p_nombres_enlace TEXT, p_apellidos_enlace TEXT, p_cargo_enlace TEXT,
    p_correo_enlace TEXT, p_clave_enlace TEXT
)
RETURNS TABLE (IdUsuario INTEGER, TipoActor TEXT, Identificador TEXT, Nombre TEXT)
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE v_id INTEGER;
BEGIN
    v_id := fn_registrar_institucion(
        p_rif, p_denominacion, p_nivel, p_decreto, p_clave_institucion,
        p_cedula_enlace, p_nombres_enlace, p_apellidos_enlace, p_cargo_enlace,
        p_correo_enlace, p_clave_enlace
    );
    SET CONSTRAINTS ALL IMMEDIATE;
    RETURN QUERY SELECT u.IdUsuario, u.TipoActor::TEXT, u.Identificador::TEXT, u.Nombre::TEXT
                   FROM v_usuario_actor u WHERE u.IdUsuario = v_id;
END;
$$;

-- 5.5 Cambio de contraseña blindado (verifica que el usuario solo cambie SU propia clave)
CREATE OR REPLACE FUNCTION fn_seg_cambiar_clave(
    p_idusuario    INTEGER,
    p_clave_actual TEXT,
    p_clave_nueva  TEXT
)
RETURNS VOID
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
    IF COALESCE(fn_app_tipo_actor(), '') <> 'admin' AND fn_app_id_usuario() IS DISTINCT FROM p_idusuario THEN
        RAISE EXCEPTION 'SEGURIDAD: solo puedes cambiar la contraseña de tu propia cuenta.';
    END IF;
    PERFORM fn_cambiar_clave(p_idusuario, p_clave_actual, p_clave_nueva);
END;
$$;
COMMENT ON FUNCTION fn_seg_cambiar_clave(INTEGER, TEXT, TEXT)
    IS 'Capa 2 · Cambio de clave verificando titularidad de sesión · Autoría: Aaron Rojas';

-- 5.6 Ajuste SECURITY DEFINER en funciones internas de triggers y utilidades de solo lectura
-- Permite que triggers de integridad/notificación y funciones de resolución de actor
-- funcionen sin abrir privilegios directos sobre usuario.Contrasena ni sobre notificaciones ajenas.
ALTER FUNCTION fn_tipo_actor(INTEGER)                     SECURITY DEFINER SET search_path = public, extensions;
ALTER FUNCTION fn_nombre_actor(INTEGER)                   SECURITY DEFINER SET search_path = public, extensions;
ALTER FUNCTION fn_crear_usuario(TEXT)                     SECURITY DEFINER SET search_path = public, extensions;
ALTER FUNCTION fn_autenticar(TEXT, TEXT, TEXT, TEXT)      SECURITY DEFINER SET search_path = public, extensions;
ALTER FUNCTION fn_cambiar_clave(INTEGER, TEXT, TEXT)      SECURITY DEFINER SET search_path = public, extensions;
ALTER FUNCTION fn_rrc01_usuario_un_actor()                SECURITY DEFINER SET search_path = public, extensions;
ALTER FUNCTION fn_vaa01_aviso_hito_no_disponible()        SECURITY DEFINER SET search_path = public, extensions;
ALTER FUNCTION fn_impacto_y_notificacion_incidencia()     SECURITY DEFINER SET search_path = public, extensions;
ALTER FUNCTION fn_incidencia_post_insert()                SECURITY DEFINER SET search_path = public, extensions;
ALTER FUNCTION fn_cerrar_incidencia_gestiona()            SECURITY DEFINER SET search_path = public, extensions;
ALTER FUNCTION fn_gestiona_activar_incidencia()           SECURITY DEFINER SET search_path = public, extensions;
-- CON-04 expone únicamente reseñas públicas (sin documento, teléfono ni datos médicos);
-- SECURITY DEFINER permite que cualquier actor lea reseñas de una ruta respetando RLS en evaluacion/visitante.
ALTER FUNCTION fn_con04_valoraciones_ruta(TEXT, TEXT, TEXT) SECURITY DEFINER SET search_path = public, extensions;


-- ############################################################################
-- SECCIÓN 6 · PRIVILEGIOS POR TABLA, COLUMNA, SECUENCIA, VISTA Y FUNCIÓN
-- Principio de mínimo privilegio: primero se revoca todo y luego se otorga
-- exactamente lo necesario a cada uno de los 7 roles + app_rutas.
-- ############################################################################

DO $$
DECLARE
    v_rol TEXT;
BEGIN
    FOREACH v_rol IN ARRAY ARRAY[
        'app_rutas', 'rol_admin', 'rol_visitante', 'rol_guia',
        'rol_comercio', 'rol_institucion', 'rol_funcionario', 'rol_auditor'
    ] LOOP
        EXECUTE format('REVOKE ALL ON SCHEMA public FROM %I', v_rol);
        EXECUTE format('REVOKE ALL ON ALL TABLES IN SCHEMA public FROM %I', v_rol);
        EXECUTE format('REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM %I', v_rol);
        EXECUTE format('REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM %I', v_rol);
        EXECUTE format('GRANT USAGE ON SCHEMA public TO %I', v_rol);
    END LOOP;
END $$;

-- ---------------------------------------------------------------------------
-- 6.1 app_rutas (cuenta de conexión): CERO tablas; solo funciones públicas de entrada
-- ---------------------------------------------------------------------------
GRANT EXECUTE ON FUNCTION
    fn_login_sistema(TEXT, TEXT, TEXT, TEXT, TEXT),
    fn_publico_estadisticas(),
    fn_publico_catalogos(),
    fn_publico_registrar_visitante(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT[], TEXT),
    fn_publico_registrar_guia(TEXT, TEXT, TEXT, TEXT, TEXT, INTEGER, NUMERIC, TEXT, TEXT, TEXT[], TEXT[], TEXT),
    fn_publico_registrar_comercio(TEXT, TEXT, TEXT, INTEGER, TEXT, TEXT, TIME, TIME, TEXT),
    fn_publico_registrar_institucion(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT)
TO app_rutas;

-- ---------------------------------------------------------------------------
-- 6.2 rol_auditor: SOLO lee la bitácora. No puede leer ni cambiar nada más.
-- ---------------------------------------------------------------------------
GRANT SELECT ON bitacora_auditoria, v_bitacora_auditoria TO rol_auditor;

-- ---------------------------------------------------------------------------
-- 6.3 rol_admin: Mantiene catálogos (territorio, categorías, hitos, red vial, paradas,
--                rutas fijas, eventos), lee datos/reportes y lee la bitácora.
--                NUNCA lee usuario.Contrasena ni comercio.CuentaBancaria ni altera la bitácora.
-- ---------------------------------------------------------------------------
GRANT SELECT, INSERT, UPDATE, DELETE ON
    -- Catálogos Módulo A
    estado, municipio, parroquia, hito, hito_horario_visita, categoria,
    clasifica_hito, evento, se_celebra_en, anclaje_ra,
    -- Catálogos y rutas fijas Módulo B
    via, nodo_vial, tramo, tramo_modo_permitido, parada, asociada_a, cercana_a,
    ruta, ruta_fija, clasifica_ruta, etapa, transita
TO rol_admin;

GRANT SELECT ON
    -- Lectura operacional de A, B y C (sin secretos)
    recorrido, visita, evaluacion,
    ruta_dinamica, ruta_dinamica_preferencia, incidencia, prorroga, gestiona, notificacion,
    visitante, visitante_accesibilidad, guia, guia_idioma, guia_especialidad, adscrito_a,
    institucion, funcionario, servicio, experiencia, incluye_hito, incluye_servicio, credencial,
    -- Bitácora (SOLO LECTURA)
    bitacora_auditoria, v_bitacora_auditoria
TO rol_admin;

-- Privilegios por columna (oculta Contrasena y CuentaBancaria)
GRANT SELECT (IdUsuario) ON usuario TO rol_admin;
GRANT SELECT (RIFComercio, RazonSocial, CategoriaComercial, Aforo, NumeroPermisoSanitario,
              HoraApertura, HoraCierre, IdUsuario) ON comercio TO rol_admin;

-- Admin puede emitir notificaciones del sistema y usar secuencias de catálogos/notificaciones
GRANT INSERT ON notificacion TO rol_admin;
GRANT USAGE, SELECT ON SEQUENCE notificacion_idnotificacion_seq TO rol_admin;

-- Vistas y reportes para rol_admin
GRANT SELECT ON
    v_evaluacion_verificada,
    v_rep_a01_conservacion_hitos, v_rep_a02_ranking_evaluaciones,
    v_rep_a03_afluencia_visitas, v_rep_a04_eventos_region_mes, v_rep_a05_recorridos_rutas,
    v_tramo_con_desnivel, v_parada_estado, v_ruta_resumen, v_incidencia_detalle,
    v_rep_b01_incidencias_region, v_rep_b02_transitabilidad_tramos,
    v_rep_b03_estado_paradas, v_rep_b04_demanda_rutas,
    v_usuario_actor, v_visitante_perfil, v_guia_ficha, v_comercio_ficha,
    v_institucion_funcionarios, v_servicio_oferente, v_experiencia_detalle,
    v_credencial_detalle, v_credenciales_del_dia, v_hito_con_entrada,
    v_rep_c01_afluencia_hito, v_rep_c02_demanda_servicios, v_rep_c03_desempeno_guias,
    v_rep_c04_perfil_visitantes, v_rep_c05_control_validaciones,
    v_rep_c04_necesidades, v_rep_c05_canjes_por_hora
TO rol_admin;

GRANT EXECUTE ON FUNCTION
    fn_app_id_usuario(), fn_app_tipo_actor(), fn_app_identificador(),
    fn_dia_semana(TIMESTAMP), fn_tipo_actor(INTEGER), fn_nombre_actor(INTEGER),
    fn_distancia_haversine_m(DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION),
    fn_con01_ficha_hito(TEXT, TEXT, TEXT, TEXT),
    fn_con04_valoraciones_ruta(TEXT, TEXT, TEXT),
    fn_con05_recursos_ra_cercanos(DOUBLE PRECISION, DOUBLE PRECISION, NUMERIC, NUMERIC),
    fn_vaa02_eventos_territorio(TEXT, TEXT),
    fn_vaa03_buscar_hitos_disponibles(TEXT, TEXT, BOOLEAN),
    fn_vaa04_historial_visitante(TEXT, TEXT),
    fn_con02_rutas_por_categoria_territorio(TEXT, TEXT, TEXT),
    fn_con03_servicios_en_ruta(TEXT, TEXT, TEXT, TEXT, NUMERIC, INTEGER),
    fn_con06_paradas_y_estado_vial_ruta(TEXT, TEXT, TEXT, BOOLEAN),
    fn_vab01_notificaciones_usuario(INTEGER, BOOLEAN),
    fn_vab01_marcar_notificacion_leida(INTEGER, INTEGER),
    fn_vab01_marcar_todas_leidas(INTEGER),
    fn_vab02_calculadora_ruta(TEXT, TEXT, TEXT),
    fn_vab03_buscar_rutas_accesibles(TEXT, TEXT, TEXT, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, TEXT),
    fn_con07_validar_credencial(TEXT, DATE),
    fn_con07_experiencias_vigentes(TEXT, TEXT, TEXT, DATE),
    fn_con07_experiencias_de_credencial(TEXT, DATE),
    fn_vac02_buscar_guias(TEXT, TEXT, TEXT, TEXT, TEXT),
    fn_vac03_experiencias_sugeridas(TEXT, TEXT, TIMESTAMP),
    fn_vac05_bandeja_funcionario(TEXT, TIMESTAMP),
    fn_vencer_credenciales(DATE)
TO rol_admin;

-- ---------------------------------------------------------------------------
-- 6.4 rol_visitante: Rutas dinámicas, credenciales, recorridos, visitas,
--                    evaluaciones e incidencias. Solo ve lo suyo (RLS).
-- ---------------------------------------------------------------------------
GRANT SELECT ON
    -- Catálogos públicos A, B y C
    estado, municipio, parroquia, hito, hito_horario_visita, categoria,
    clasifica_hito, evento, se_celebra_en, anclaje_ra,
    via, nodo_vial, tramo, tramo_modo_permitido, parada, asociada_a, cercana_a,
    ruta_fija, prorroga,
    guia, guia_idioma, guia_especialidad, adscrito_a, institucion,
    servicio, experiencia, incluye_hito, incluye_servicio
TO rol_visitante;

-- Columnas públicas (sin Contrasena ni CuentaBancaria)
GRANT SELECT (IdUsuario) ON usuario TO rol_visitante;
GRANT DELETE ON usuario TO rol_visitante; -- Solo su propia fila vía RLS al eliminar su cuenta
GRANT SELECT (RIFComercio, RazonSocial, CategoriaComercial, Aforo, NumeroPermisoSanitario,
              HoraApertura, HoraCierre, IdUsuario) ON comercio TO rol_visitante;

-- Perfil propio (no cambia TipoDocumento, NumeroDocumento ni IdUsuario)
GRANT SELECT, DELETE ON visitante TO rol_visitante;
GRANT UPDATE (Nombres, Apellidos, PaisOrigen, IdiomaNativo, TelefonoEmergencia, GrupoSanguineo)
    ON visitante TO rol_visitante;
GRANT SELECT, INSERT, UPDATE, DELETE ON visitante_accesibilidad TO rol_visitante;

-- Rutas dinámicas propias (RLS filtra y limita escritura a sus rutas dinámicas)
GRANT SELECT, INSERT, UPDATE, DELETE ON
    ruta, ruta_dinamica, ruta_dinamica_preferencia, clasifica_ruta, etapa, transita
TO rol_visitante;

-- Experiencia del visitante (Módulo A · RLS solo lo suyo)
GRANT SELECT, INSERT, UPDATE ON recorrido TO rol_visitante;
GRANT SELECT, INSERT ON visita TO rol_visitante;
GRANT SELECT, INSERT, UPDATE, DELETE ON evaluacion TO rol_visitante;
GRANT USAGE, SELECT ON SEQUENCE evaluacion_codigoevaluacion_seq TO rol_visitante;

-- Credenciales propias (Módulo C · RLS solo lo suyo; solo puede cancelar su estatus)
GRANT SELECT, INSERT ON credencial TO rol_visitante;
GRANT UPDATE (Estatus) ON credencial TO rol_visitante;

-- Incidencias (reporta preliminares; no modifica ni elimina) y Notificaciones propias
GRANT SELECT, INSERT ON incidencia TO rol_visitante;
GRANT USAGE, SELECT ON SEQUENCE incidencia_numeroreporte_seq TO rol_visitante;
GRANT SELECT ON notificacion TO rol_visitante;
GRANT UPDATE (EstatusLectura) ON notificacion TO rol_visitante;

-- Vistas y funciones permitidas para rol_visitante
GRANT SELECT ON
    v_evaluacion_verificada,
    v_tramo_con_desnivel, v_parada_estado, v_ruta_resumen,
    v_visitante_perfil, v_guia_ficha, v_comercio_ficha,
    v_servicio_oferente, v_experiencia_detalle, v_credencial_detalle,
    v_hito_con_entrada, v_rep_c03_desempeno_guias
TO rol_visitante;

GRANT EXECUTE ON FUNCTION
    fn_app_id_usuario(), fn_app_tipo_actor(), fn_app_identificador(),
    fn_rls_doc_visitante_actual(),
    fn_rls_es_visitante_actual(VARCHAR, VARCHAR),
    fn_rls_ruta_es_del_visitante_actual(VARCHAR, VARCHAR, VARCHAR),
    fn_rls_ruta_visible_visitante(VARCHAR, VARCHAR, VARCHAR),
    fn_dia_semana(TIMESTAMP), fn_tipo_actor(INTEGER), fn_nombre_actor(INTEGER),
    fn_seg_cambiar_clave(INTEGER, TEXT, TEXT),
    fn_cambiar_clave(INTEGER, TEXT, TEXT),
    fn_emitir_credencial(TEXT, TEXT, TIMESTAMP, INTEGER, TEXT, TEXT, TEXT, TEXT, TEXT),
    fn_distancia_haversine_m(DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION),
    fn_con01_ficha_hito(TEXT, TEXT, TEXT, TEXT),
    fn_con04_valoraciones_ruta(TEXT, TEXT, TEXT),
    fn_con05_recursos_ra_cercanos(DOUBLE PRECISION, DOUBLE PRECISION, NUMERIC, NUMERIC),
    fn_vaa02_eventos_territorio(TEXT, TEXT),
    fn_vaa03_buscar_hitos_disponibles(TEXT, TEXT, BOOLEAN),
    fn_vaa04_historial_visitante(TEXT, TEXT),
    fn_con02_rutas_por_categoria_territorio(TEXT, TEXT, TEXT),
    fn_con03_servicios_en_ruta(TEXT, TEXT, TEXT, TEXT, NUMERIC, INTEGER),
    fn_con06_paradas_y_estado_vial_ruta(TEXT, TEXT, TEXT, BOOLEAN),
    fn_con07_validar_credencial(TEXT, DATE),
    fn_con07_experiencias_vigentes(TEXT, TEXT, TEXT, DATE),
    fn_con07_experiencias_de_credencial(TEXT, DATE),
    fn_vac02_buscar_guias(TEXT, TEXT, TEXT, TEXT, TEXT),
    fn_vac03_experiencias_sugeridas(TEXT, TEXT, TIMESTAMP),
    fn_vab01_notificaciones_usuario(INTEGER, BOOLEAN),
    fn_vab01_marcar_notificacion_leida(INTEGER, INTEGER),
    fn_vab01_marcar_todas_leidas(INTEGER),
    fn_vab02_calculadora_ruta(TEXT, TEXT, TEXT),
    fn_vab03_buscar_rutas_accesibles(TEXT, TEXT, TEXT, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, TEXT)
TO rol_visitante;

-- ---------------------------------------------------------------------------
-- 6.5 rol_guia: Su perfil y servicios, adscripción a rutas, dirige experiencias,
--               valida credenciales y reporta incidencias preliminares.
-- ---------------------------------------------------------------------------
GRANT SELECT ON
    estado, municipio, parroquia, hito, hito_horario_visita, categoria,
    clasifica_hito, evento, se_celebra_en, anclaje_ra,
    via, nodo_vial, tramo, tramo_modo_permitido, parada, asociada_a, cercana_a,
    ruta, ruta_fija, ruta_dinamica, ruta_dinamica_preferencia, clasifica_ruta, etapa, transita, prorroga,
    guia, institucion
TO rol_guia;

GRANT SELECT (IdUsuario) ON usuario TO rol_guia;
GRANT SELECT (RIFComercio, RazonSocial, CategoriaComercial, Aforo, NumeroPermisoSanitario,
              HoraApertura, HoraCierre, IdUsuario) ON comercio TO rol_guia;
-- Datos de visitante estrictamente no médicos y solo para sus credenciales (RLS)
GRANT SELECT (TipoDocumento, NumeroDocumento, Nombres, Apellidos, PaisOrigen, IdiomaNativo)
    ON visitante TO rol_guia;

-- Perfil propio, idiomas, especialidades y adscripción a rutas (RLS)
GRANT UPDATE (Nombres, Apellidos, Acreditacion, AniosTrayectoria, TarifaHoraria, EstadoZona, MunicipioZona)
    ON guia TO rol_guia;
GRANT SELECT, INSERT, UPDATE, DELETE ON guia_idioma, guia_especialidad, adscrito_a TO rol_guia;

-- Servicios y experiencias propias (RLS)
GRANT SELECT, INSERT, UPDATE, DELETE ON servicio, experiencia, incluye_hito, incluye_servicio TO rol_guia;

-- Validación de credenciales asignadas (RLS)
GRANT SELECT ON credencial TO rol_guia;
GRANT UPDATE (Estatus, FechaHoraCanje) ON credencial TO rol_guia;

-- Incidencias (reporta preliminares) y Notificaciones propias
GRANT SELECT, INSERT ON incidencia TO rol_guia;
GRANT USAGE, SELECT ON SEQUENCE incidencia_numeroreporte_seq TO rol_guia;
GRANT SELECT ON notificacion TO rol_guia;
GRANT UPDATE (EstatusLectura) ON notificacion TO rol_guia;

-- Vistas y reportes permitidos para rol_guia
GRANT SELECT ON
    v_rep_a01_conservacion_hitos, v_rep_a02_ranking_evaluaciones,
    v_rep_a03_afluencia_visitas, v_rep_a04_eventos_region_mes, v_rep_a05_recorridos_rutas,
    v_tramo_con_desnivel, v_parada_estado, v_ruta_resumen,
    v_rep_b01_incidencias_region, v_rep_b02_transitabilidad_tramos,
    v_rep_b03_estado_paradas, v_rep_b04_demanda_rutas,
    v_guia_ficha, v_comercio_ficha, v_servicio_oferente,
    v_experiencia_detalle, v_credencial_detalle, v_credenciales_del_dia,
    v_rep_c02_demanda_servicios, v_rep_c03_desempeno_guias,
    v_rep_c05_control_validaciones, v_rep_c05_canjes_por_hora
TO rol_guia;

GRANT EXECUTE ON FUNCTION
    fn_app_id_usuario(), fn_app_tipo_actor(), fn_app_identificador(),
    fn_rls_es_guia_actual(VARCHAR, VARCHAR),
    fn_rls_experiencia_es_propia(VARCHAR, DATE),
    fn_rls_visitante_de_validador(VARCHAR, VARCHAR),
    fn_rls_servicio_es_propio(VARCHAR),
    fn_dia_semana(TIMESTAMP), fn_tipo_actor(INTEGER), fn_nombre_actor(INTEGER),
    fn_seg_cambiar_clave(INTEGER, TEXT, TEXT),
    fn_cambiar_clave(INTEGER, TEXT, TEXT),
    fn_canjear_credencial(TEXT, INTEGER, TIMESTAMP),
    fn_distancia_haversine_m(DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION),
    fn_con01_ficha_hito(TEXT, TEXT, TEXT, TEXT),
    fn_con04_valoraciones_ruta(TEXT, TEXT, TEXT),
    fn_con05_recursos_ra_cercanos(DOUBLE PRECISION, DOUBLE PRECISION, NUMERIC, NUMERIC),
    fn_vaa02_eventos_territorio(TEXT, TEXT),
    fn_vaa03_buscar_hitos_disponibles(TEXT, TEXT, BOOLEAN),
    fn_con02_rutas_por_categoria_territorio(TEXT, TEXT, TEXT),
    fn_con03_servicios_en_ruta(TEXT, TEXT, TEXT, TEXT, NUMERIC, INTEGER),
    fn_con06_paradas_y_estado_vial_ruta(TEXT, TEXT, TEXT, BOOLEAN),
    fn_con07_validar_credencial(TEXT, DATE),
    fn_con07_experiencias_vigentes(TEXT, TEXT, TEXT, DATE),
    fn_con07_experiencias_de_credencial(TEXT, DATE),
    fn_vac02_buscar_guias(TEXT, TEXT, TEXT, TEXT, TEXT),
    fn_vab01_notificaciones_usuario(INTEGER, BOOLEAN),
    fn_vab01_marcar_notificacion_leida(INTEGER, INTEGER),
    fn_vab01_marcar_todas_leidas(INTEGER),
    fn_vab02_calculadora_ruta(TEXT, TEXT, TEXT),
    fn_vab03_buscar_rutas_accesibles(TEXT, TEXT, TEXT, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, TEXT)
TO rol_guia;

-- ---------------------------------------------------------------------------
-- 6.6 rol_comercio: Sus servicios y experiencias; valida credenciales en su local.
--                   Solo él ve y edita su propia CuentaBancaria (RLS en comercio).
-- ---------------------------------------------------------------------------
GRANT SELECT ON
    estado, municipio, parroquia, hito, hito_horario_visita, categoria,
    clasifica_hito, evento, se_celebra_en, anclaje_ra,
    via, nodo_vial, tramo, tramo_modo_permitido, parada, asociada_a, cercana_a,
    ruta, ruta_fija, ruta_dinamica, ruta_dinamica_preferencia, clasifica_ruta, etapa, transita, incidencia, prorroga,
    guia, guia_idioma, guia_especialidad, adscrito_a, institucion
TO rol_comercio;

GRANT SELECT (IdUsuario) ON usuario TO rol_comercio;
GRANT SELECT (TipoDocumento, NumeroDocumento, Nombres, Apellidos, PaisOrigen, IdiomaNativo)
    ON visitante TO rol_comercio;

-- Ficha propia (incluye su CuentaBancaria únicamente para su propia fila por RLS)
GRANT SELECT ON comercio TO rol_comercio;
GRANT UPDATE (RazonSocial, CategoriaComercial, Aforo, NumeroPermisoSanitario,
              CuentaBancaria, HoraApertura, HoraCierre)
    ON comercio TO rol_comercio;

-- Servicios y experiencias propias (RLS)
GRANT SELECT, INSERT, UPDATE, DELETE ON servicio, experiencia, incluye_hito, incluye_servicio TO rol_comercio;

-- Validación de credenciales en su local (RLS)
GRANT SELECT ON credencial TO rol_comercio;
GRANT UPDATE (Estatus, FechaHoraCanje) ON credencial TO rol_comercio;

-- Notificaciones propias (NO puede insertar incidencias: RR-B-10)
GRANT SELECT ON notificacion TO rol_comercio;
GRANT UPDATE (EstatusLectura) ON notificacion TO rol_comercio;

-- Vistas y reportes permitidos para rol_comercio
GRANT SELECT ON
    v_tramo_con_desnivel, v_parada_estado, v_ruta_resumen,
    v_guia_ficha, v_comercio_ficha, v_servicio_oferente,
    v_experiencia_detalle, v_credencial_detalle, v_credenciales_del_dia,
    v_rep_c02_demanda_servicios, v_rep_c05_control_validaciones, v_rep_c05_canjes_por_hora
TO rol_comercio;

GRANT EXECUTE ON FUNCTION
    fn_app_id_usuario(), fn_app_tipo_actor(), fn_app_identificador(),
    fn_rls_es_comercio_actual(VARCHAR),
    fn_rls_experiencia_es_propia(VARCHAR, DATE),
    fn_rls_visitante_de_validador(VARCHAR, VARCHAR),
    fn_rls_servicio_es_propio(VARCHAR),
    fn_dia_semana(TIMESTAMP), fn_tipo_actor(INTEGER), fn_nombre_actor(INTEGER),
    fn_seg_cambiar_clave(INTEGER, TEXT, TEXT),
    fn_cambiar_clave(INTEGER, TEXT, TEXT),
    fn_canjear_credencial(TEXT, INTEGER, TIMESTAMP),
    fn_distancia_haversine_m(DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION),
    fn_con01_ficha_hito(TEXT, TEXT, TEXT, TEXT),
    fn_con04_valoraciones_ruta(TEXT, TEXT, TEXT),
    fn_con05_recursos_ra_cercanos(DOUBLE PRECISION, DOUBLE PRECISION, NUMERIC, NUMERIC),
    fn_vaa02_eventos_territorio(TEXT, TEXT),
    fn_vaa03_buscar_hitos_disponibles(TEXT, TEXT, BOOLEAN),
    fn_con02_rutas_por_categoria_territorio(TEXT, TEXT, TEXT),
    fn_con03_servicios_en_ruta(TEXT, TEXT, TEXT, TEXT, NUMERIC, INTEGER),
    fn_con06_paradas_y_estado_vial_ruta(TEXT, TEXT, TEXT, BOOLEAN),
    fn_con07_validar_credencial(TEXT, DATE),
    fn_con07_experiencias_vigentes(TEXT, TEXT, TEXT, DATE),
    fn_con07_experiencias_de_credencial(TEXT, DATE),
    fn_vab01_notificaciones_usuario(INTEGER, BOOLEAN),
    fn_vab01_marcar_notificacion_leida(INTEGER, INTEGER),
    fn_vab01_marcar_todas_leidas(INTEGER),
    fn_vab02_calculadora_ruta(TEXT, TEXT, TEXT),
    fn_vab03_buscar_rutas_accesibles(TEXT, TEXT, TEXT, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, TEXT)
TO rol_comercio;

-- ---------------------------------------------------------------------------
-- 6.7 rol_institucion: Sus funcionarios y su enlace, eventos, sus servicios y reportes.
--                      DEL HITO SOLO CAMBIA EL ESTADO OPERATIVO (privilegio por columna).
-- ---------------------------------------------------------------------------
GRANT SELECT ON
    estado, municipio, parroquia, hito, hito_horario_visita, categoria,
    clasifica_hito, anclaje_ra, recorrido, visita, evaluacion,
    via, nodo_vial, tramo, tramo_modo_permitido, parada, asociada_a, cercana_a,
    ruta, ruta_fija, ruta_dinamica, ruta_dinamica_preferencia, clasifica_ruta, etapa, transita,
    incidencia, prorroga, gestiona,
    visitante, visitante_accesibilidad, guia, guia_idioma, guia_especialidad, adscrito_a,
    experiencia, incluye_hito, incluye_servicio, credencial
TO rol_institucion;

-- Privilegio por columna en HITO: del hito SOLO cambia EstadoOperativo
GRANT UPDATE (EstadoOperativo) ON hito TO rol_institucion;

-- Privilegios por columna en USUARIO y COMERCIO (nunca Contrasena ni CuentaBancaria)
GRANT SELECT (IdUsuario) ON usuario TO rol_institucion;
GRANT DELETE ON usuario TO rol_institucion; -- Solo al eliminar un funcionario propio (RLS)
GRANT SELECT (RIFComercio, RazonSocial, CategoriaComercial, Aforo, NumeroPermisoSanitario,
              HoraApertura, HoraCierre, IdUsuario) ON comercio TO rol_institucion;

-- Su institución y su enlace (RLS solo propia), y sus funcionarios (RLS solo de su RIF)
GRANT SELECT ON institucion TO rol_institucion;
GRANT UPDATE (DenominacionOficial, NivelTerritorial, DecretoAdscripcion, CedulaEnlace)
    ON institucion TO rol_institucion;
GRANT SELECT, INSERT, UPDATE, DELETE ON funcionario TO rol_institucion;

-- Eventos culturales (Módulo A) y Servicios propios (Módulo C · RLS)
GRANT SELECT, INSERT, UPDATE, DELETE ON evento, se_celebra_en, servicio TO rol_institucion;

-- Notificaciones propias
GRANT SELECT ON notificacion TO rol_institucion;
GRANT UPDATE (EstatusLectura) ON notificacion TO rol_institucion;

-- Vistas y reportes permitidos para rol_institucion
GRANT SELECT ON
    v_evaluacion_verificada,
    v_rep_a01_conservacion_hitos, v_rep_a02_ranking_evaluaciones,
    v_rep_a03_afluencia_visitas, v_rep_a04_eventos_region_mes, v_rep_a05_recorridos_rutas,
    v_tramo_con_desnivel, v_parada_estado, v_ruta_resumen, v_incidencia_detalle,
    v_rep_b01_incidencias_region, v_rep_b02_transitabilidad_tramos,
    v_rep_b03_estado_paradas, v_rep_b04_demanda_rutas,
    v_usuario_actor, v_visitante_perfil, v_guia_ficha, v_comercio_ficha,
    v_institucion_funcionarios, v_servicio_oferente, v_experiencia_detalle,
    v_credencial_detalle, v_credenciales_del_dia, v_hito_con_entrada,
    v_rep_c01_afluencia_hito, v_rep_c02_demanda_servicios, v_rep_c03_desempeno_guias,
    v_rep_c04_perfil_visitantes, v_rep_c05_control_validaciones,
    v_rep_c04_necesidades, v_rep_c05_canjes_por_hora
TO rol_institucion;

GRANT EXECUTE ON FUNCTION
    fn_app_id_usuario(), fn_app_tipo_actor(), fn_app_identificador(),
    fn_rls_rif_institucion_actual(),
    fn_dia_semana(TIMESTAMP), fn_tipo_actor(INTEGER), fn_nombre_actor(INTEGER),
    fn_crear_usuario(TEXT),
    fn_registrar_funcionario(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT),
    fn_seg_cambiar_clave(INTEGER, TEXT, TEXT),
    fn_cambiar_clave(INTEGER, TEXT, TEXT),
    fn_distancia_haversine_m(DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION),
    fn_con01_ficha_hito(TEXT, TEXT, TEXT, TEXT),
    fn_con04_valoraciones_ruta(TEXT, TEXT, TEXT),
    fn_con05_recursos_ra_cercanos(DOUBLE PRECISION, DOUBLE PRECISION, NUMERIC, NUMERIC),
    fn_vaa02_eventos_territorio(TEXT, TEXT),
    fn_vaa03_buscar_hitos_disponibles(TEXT, TEXT, BOOLEAN),
    fn_vaa04_historial_visitante(TEXT, TEXT),
    fn_con02_rutas_por_categoria_territorio(TEXT, TEXT, TEXT),
    fn_con03_servicios_en_ruta(TEXT, TEXT, TEXT, TEXT, NUMERIC, INTEGER),
    fn_con06_paradas_y_estado_vial_ruta(TEXT, TEXT, TEXT, BOOLEAN),
    fn_con07_validar_credencial(TEXT, DATE),
    fn_con07_experiencias_vigentes(TEXT, TEXT, TEXT, DATE),
    fn_con07_experiencias_de_credencial(TEXT, DATE),
    fn_vac02_buscar_guias(TEXT, TEXT, TEXT, TEXT, TEXT),
    fn_vab01_notificaciones_usuario(INTEGER, BOOLEAN),
    fn_vab01_marcar_notificacion_leida(INTEGER, INTEGER),
    fn_vab01_marcar_todas_leidas(INTEGER),
    fn_vab02_calculadora_ruta(TEXT, TEXT, TEXT),
    fn_vab03_buscar_rutas_accesibles(TEXT, TEXT, TEXT, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, TEXT)
TO rol_institucion;

-- ---------------------------------------------------------------------------
-- 6.8 rol_funcionario: Confirma, prorroga y cierra las incidencias de su institución.
-- ---------------------------------------------------------------------------
GRANT SELECT ON
    estado, municipio, parroquia, hito, hito_horario_visita, categoria,
    clasifica_hito, evento, se_celebra_en, anclaje_ra,
    via, nodo_vial, tramo, tramo_modo_permitido, parada, asociada_a, cercana_a,
    ruta, ruta_fija, ruta_dinamica, ruta_dinamica_preferencia, clasifica_ruta, etapa, transita,
    guia, guia_idioma, guia_especialidad, adscrito_a, institucion,
    servicio, experiencia, incluye_hito, incluye_servicio, credencial
TO rol_funcionario;

GRANT SELECT (IdUsuario) ON usuario TO rol_funcionario;
GRANT SELECT (RIFComercio, RazonSocial, CategoriaComercial, Aforo, NumeroPermisoSanitario,
              HoraApertura, HoraCierre, IdUsuario) ON comercio TO rol_funcionario;
GRANT SELECT (TipoDocumento, NumeroDocumento, Nombres, Apellidos, PaisOrigen, IdiomaNativo, IdUsuario)
    ON visitante TO rol_funcionario;

-- Su perfil y consulta de compañeros de su misma institución (RLS)
GRANT SELECT ON funcionario TO rol_funcionario;
GRANT UPDATE (Nombres, Apellidos, Cargo, CorreoInstitucional) ON funcionario TO rol_funcionario;

-- Ciclo de incidencias (REQ-B-06..08): reportar, confirmar, prorrogar y cerrar (SIN DELETE)
GRANT SELECT, INSERT ON incidencia TO rol_funcionario;
GRANT UPDATE (Estatus, FechaEstimadaResolucion, Severidad, Narrativa) ON incidencia TO rol_funcionario;
GRANT USAGE, SELECT ON SEQUENCE incidencia_numeroreporte_seq TO rol_funcionario;

GRANT SELECT, INSERT ON gestiona TO rol_funcionario;
GRANT UPDATE (FechaHoraCierre) ON gestiona TO rol_funcionario;

GRANT SELECT, INSERT ON prorroga TO rol_funcionario;

-- Notificaciones propias
GRANT SELECT ON notificacion TO rol_funcionario;
GRANT UPDATE (EstatusLectura) ON notificacion TO rol_funcionario;

-- Vistas y reportes permitidos para rol_funcionario
GRANT SELECT ON
    v_tramo_con_desnivel, v_parada_estado, v_ruta_resumen, v_incidencia_detalle,
    v_rep_b01_incidencias_region, v_rep_b02_transitabilidad_tramos,
    v_rep_b03_estado_paradas, v_rep_b04_demanda_rutas,
    v_usuario_actor, v_guia_ficha, v_comercio_ficha, v_institucion_funcionarios,
    v_servicio_oferente, v_experiencia_detalle, v_credencial_detalle,
    v_rep_c01_afluencia_hito
TO rol_funcionario;

GRANT EXECUTE ON FUNCTION
    fn_app_id_usuario(), fn_app_tipo_actor(), fn_app_identificador(),
    fn_rls_rif_institucion_actual(),
    fn_rls_cedula_funcionario_actual(),
    fn_rls_es_funcionario_misma_institucion(VARCHAR),
    fn_rls_gestiona_incidencia_actual(INTEGER),
    fn_rls_incidencia_de_institucion(INTEGER),
    fn_dia_semana(TIMESTAMP), fn_tipo_actor(INTEGER), fn_nombre_actor(INTEGER),
    fn_seg_cambiar_clave(INTEGER, TEXT, TEXT),
    fn_cambiar_clave(INTEGER, TEXT, TEXT),
    fn_distancia_haversine_m(DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION),
    fn_con01_ficha_hito(TEXT, TEXT, TEXT, TEXT),
    fn_con04_valoraciones_ruta(TEXT, TEXT, TEXT),
    fn_con05_recursos_ra_cercanos(DOUBLE PRECISION, DOUBLE PRECISION, NUMERIC, NUMERIC),
    fn_vaa02_eventos_territorio(TEXT, TEXT),
    fn_vaa03_buscar_hitos_disponibles(TEXT, TEXT, BOOLEAN),
    fn_con02_rutas_por_categoria_territorio(TEXT, TEXT, TEXT),
    fn_con03_servicios_en_ruta(TEXT, TEXT, TEXT, TEXT, NUMERIC, INTEGER),
    fn_con06_paradas_y_estado_vial_ruta(TEXT, TEXT, TEXT, BOOLEAN),
    fn_vac05_bandeja_funcionario(TEXT, TIMESTAMP),
    fn_vab01_notificaciones_usuario(INTEGER, BOOLEAN),
    fn_vab01_marcar_notificacion_leida(INTEGER, INTEGER),
    fn_vab01_marcar_todas_leidas(INTEGER),
    fn_vab02_calculadora_ruta(TEXT, TEXT, TEXT),
    fn_vab03_buscar_rutas_accesibles(TEXT, TEXT, TEXT, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, TEXT)
TO rol_funcionario;


-- ############################################################################
-- SECCIÓN 7 · SEGURIDAD POR FILA (RLS) Y VISTAS CON security_invoker
-- Garantiza que cada usuario vea y modifique únicamente los registros que le
-- corresponden, incluso si intenta consultar tablas o vistas directamente.
-- ############################################################################

-- 7.1 Activar security_invoker en vistas de detalle y reportes por propietario
-- (PostgreSQL 15+/17: las vistas respetan los permisos y RLS del rol que consulta).
-- Las vistas agregadas públicas (v_rep_a01..a05, v_rep_b04_demanda_rutas,
-- v_rep_c03_desempeno_guias, v_hito_con_entrada) mantienen propietario para agregar
-- métricas sin exponer filas individuales de otros visitantes.
ALTER VIEW v_evaluacion_verificada        SET (security_invoker = true);
ALTER VIEW v_usuario_actor                SET (security_invoker = true);
ALTER VIEW v_visitante_perfil             SET (security_invoker = true);
ALTER VIEW v_comercio_ficha               SET (security_invoker = true);
ALTER VIEW v_institucion_funcionarios     SET (security_invoker = true);
ALTER VIEW v_credencial_detalle           SET (security_invoker = true);
ALTER VIEW v_credenciales_del_dia         SET (security_invoker = true);
ALTER VIEW v_ruta_resumen                 SET (security_invoker = true);
ALTER VIEW v_incidencia_detalle           SET (security_invoker = true);
ALTER VIEW v_rep_c02_demanda_servicios    SET (security_invoker = true);
ALTER VIEW v_rep_c05_control_validaciones SET (security_invoker = true);
ALTER VIEW v_rep_c05_canjes_por_hora      SET (security_invoker = true);
ALTER VIEW v_bitacora_auditoria           SET (security_invoker = true);

-- 7.2 Habilitar RLS en cuenta_sistema y bitacora_auditoria
ALTER TABLE cuenta_sistema     ENABLE ROW LEVEL SECURITY;
ALTER TABLE bitacora_auditoria ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS pol_bitacora_lectura ON bitacora_auditoria;
CREATE POLICY pol_bitacora_lectura ON bitacora_auditoria
    FOR SELECT TO rol_admin, rol_auditor
    USING (TRUE);

-- 7.3 USUARIO (solo IdUsuario; delete restringido a propia cuenta o funcionario recién eliminado)
ALTER TABLE usuario ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS pol_usuario_select ON usuario;
CREATE POLICY pol_usuario_select ON usuario
    FOR SELECT TO rol_admin, rol_visitante, rol_guia, rol_comercio, rol_institucion, rol_funcionario
    USING (TRUE);

DROP POLICY IF EXISTS pol_usuario_delete_visitante ON usuario;
CREATE POLICY pol_usuario_delete_visitante ON usuario
    FOR DELETE TO rol_visitante
    USING (IdUsuario = fn_app_id_usuario());

DROP POLICY IF EXISTS pol_usuario_delete_institucion ON usuario;
CREATE POLICY pol_usuario_delete_institucion ON usuario
    FOR DELETE TO rol_institucion
    -- Solo permite borrar la cuenta huérfana de un funcionario recién eliminado en la misma transacción
    USING (fn_tipo_actor(IdUsuario) IS NULL);

-- 7.4 VISITANTE y VISITANTE_ACCESIBILIDAD (visitante solo ve/edita lo suyo)
ALTER TABLE visitante               ENABLE ROW LEVEL SECURITY;
ALTER TABLE visitante_accesibilidad ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS pol_visitante_propio ON visitante;
CREATE POLICY pol_visitante_propio ON visitante
    FOR ALL TO rol_visitante
    USING (IdUsuario = fn_app_id_usuario())
    WITH CHECK (IdUsuario = fn_app_id_usuario());

DROP POLICY IF EXISTS pol_visitante_validador ON visitante;
CREATE POLICY pol_visitante_validador ON visitante
    FOR SELECT TO rol_guia, rol_comercio
    USING (fn_rls_visitante_de_validador(TipoDocumento, NumeroDocumento));

DROP POLICY IF EXISTS pol_visitante_gestion ON visitante;
CREATE POLICY pol_visitante_gestion ON visitante
    FOR SELECT TO rol_admin, rol_institucion, rol_funcionario
    USING (TRUE);

DROP POLICY IF EXISTS pol_vis_acc_propio ON visitante_accesibilidad;
CREATE POLICY pol_vis_acc_propio ON visitante_accesibilidad
    FOR ALL TO rol_visitante
    USING (fn_rls_es_visitante_actual(TipoDocumento, NumeroDocumento))
    WITH CHECK (fn_rls_es_visitante_actual(TipoDocumento, NumeroDocumento));

DROP POLICY IF EXISTS pol_vis_acc_reportes ON visitante_accesibilidad;
CREATE POLICY pol_vis_acc_reportes ON visitante_accesibilidad
    FOR SELECT TO rol_admin, rol_institucion
    USING (TRUE);

-- 7.5 MÓDULO A (RECORRIDO, VISITA, EVALUACION: visitante solo ve y gestiona lo suyo)
ALTER TABLE recorrido  ENABLE ROW LEVEL SECURITY;
ALTER TABLE visita     ENABLE ROW LEVEL SECURITY;
ALTER TABLE evaluacion ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS pol_recorrido_visitante ON recorrido;
CREATE POLICY pol_recorrido_visitante ON recorrido
    FOR ALL TO rol_visitante
    USING (fn_rls_es_visitante_actual(TipoDocumento, NumeroDocumento))
    WITH CHECK (fn_rls_es_visitante_actual(TipoDocumento, NumeroDocumento));

DROP POLICY IF EXISTS pol_recorrido_gestion ON recorrido;
CREATE POLICY pol_recorrido_gestion ON recorrido
    FOR SELECT TO rol_admin, rol_institucion
    USING (TRUE);

DROP POLICY IF EXISTS pol_visita_visitante ON visita;
CREATE POLICY pol_visita_visitante ON visita
    FOR ALL TO rol_visitante
    USING (fn_rls_es_visitante_actual(TipoDocumento, NumeroDocumento))
    WITH CHECK (fn_rls_es_visitante_actual(TipoDocumento, NumeroDocumento));

DROP POLICY IF EXISTS pol_visita_gestion ON visita;
CREATE POLICY pol_visita_gestion ON visita
    FOR SELECT TO rol_admin, rol_institucion
    USING (TRUE);

DROP POLICY IF EXISTS pol_evaluacion_visitante ON evaluacion;
CREATE POLICY pol_evaluacion_visitante ON evaluacion
    FOR ALL TO rol_visitante
    USING (fn_rls_es_visitante_actual(TipoDocumento, NumeroDocumento))
    WITH CHECK (fn_rls_es_visitante_actual(TipoDocumento, NumeroDocumento));

DROP POLICY IF EXISTS pol_evaluacion_gestion ON evaluacion;
CREATE POLICY pol_evaluacion_gestion ON evaluacion
    FOR SELECT TO rol_admin, rol_institucion
    USING (TRUE);

-- 7.6 MÓDULO B · RUTAS (visitante ve rutas fijas + solo SUS rutas dinámicas)
ALTER TABLE ruta                      ENABLE ROW LEVEL SECURITY;
ALTER TABLE ruta_dinamica             ENABLE ROW LEVEL SECURITY;
ALTER TABLE ruta_dinamica_preferencia ENABLE ROW LEVEL SECURITY;
ALTER TABLE clasifica_ruta            ENABLE ROW LEVEL SECURITY;
ALTER TABLE etapa                     ENABLE ROW LEVEL SECURITY;
ALTER TABLE transita                  ENABLE ROW LEVEL SECURITY;

-- RUTA
DROP POLICY IF EXISTS pol_ruta_admin ON ruta;
CREATE POLICY pol_ruta_admin ON ruta
    FOR ALL TO rol_admin USING (TRUE) WITH CHECK (TRUE);

DROP POLICY IF EXISTS pol_ruta_lectura_general ON ruta;
CREATE POLICY pol_ruta_lectura_general ON ruta
    FOR SELECT TO rol_guia, rol_comercio, rol_institucion, rol_funcionario
    USING (TRUE);

DROP POLICY IF EXISTS pol_ruta_visitante_select ON ruta;
CREATE POLICY pol_ruta_visitante_select ON ruta
    FOR SELECT TO rol_visitante
    USING (fn_rls_ruta_visible_visitante(NombreEstado, NombreMunicipio, NombreRuta));

DROP POLICY IF EXISTS pol_ruta_visitante_insert ON ruta;
CREATE POLICY pol_ruta_visitante_insert ON ruta
    FOR INSERT TO rol_visitante
    WITH CHECK (TRUE);

DROP POLICY IF EXISTS pol_ruta_visitante_mod ON ruta;
CREATE POLICY pol_ruta_visitante_mod ON ruta
    FOR UPDATE TO rol_visitante
    USING (fn_rls_ruta_es_del_visitante_actual(NombreEstado, NombreMunicipio, NombreRuta))
    WITH CHECK (fn_rls_ruta_es_del_visitante_actual(NombreEstado, NombreMunicipio, NombreRuta));

DROP POLICY IF EXISTS pol_ruta_visitante_del ON ruta;
CREATE POLICY pol_ruta_visitante_del ON ruta
    FOR DELETE TO rol_visitante
    USING (fn_rls_ruta_es_del_visitante_actual(NombreEstado, NombreMunicipio, NombreRuta));

-- RUTA_DINAMICA
DROP POLICY IF EXISTS pol_rdin_visitante ON ruta_dinamica;
CREATE POLICY pol_rdin_visitante ON ruta_dinamica
    FOR ALL TO rol_visitante
    USING (fn_rls_es_visitante_actual(TipoDocumento, NumeroDocumento))
    WITH CHECK (fn_rls_es_visitante_actual(TipoDocumento, NumeroDocumento));

DROP POLICY IF EXISTS pol_rdin_gestion ON ruta_dinamica;
CREATE POLICY pol_rdin_gestion ON ruta_dinamica
    FOR SELECT TO rol_admin, rol_institucion, rol_funcionario
    USING (TRUE);

-- RUTA_DINAMICA_PREFERENCIA
DROP POLICY IF EXISTS pol_rpref_visitante ON ruta_dinamica_preferencia;
CREATE POLICY pol_rpref_visitante ON ruta_dinamica_preferencia
    FOR ALL TO rol_visitante
    USING (fn_rls_ruta_es_del_visitante_actual(NombreEstado, NombreMunicipio, NombreRuta))
    WITH CHECK (fn_rls_ruta_es_del_visitante_actual(NombreEstado, NombreMunicipio, NombreRuta));

DROP POLICY IF EXISTS pol_rpref_gestion ON ruta_dinamica_preferencia;
CREATE POLICY pol_rpref_gestion ON ruta_dinamica_preferencia
    FOR SELECT TO rol_admin, rol_institucion, rol_funcionario
    USING (TRUE);

-- CLASIFICA_RUTA, ETAPA, TRANSITA (visitante solo modifica las de sus rutas dinámicas)
DROP POLICY IF EXISTS pol_clasaruta_admin ON clasifica_ruta;
CREATE POLICY pol_clasaruta_admin ON clasifica_ruta
    FOR ALL TO rol_admin USING (TRUE) WITH CHECK (TRUE);

DROP POLICY IF EXISTS pol_clasaruta_lectura ON clasifica_ruta;
CREATE POLICY pol_clasaruta_lectura ON clasifica_ruta
    FOR SELECT TO rol_guia, rol_comercio, rol_institucion, rol_funcionario
    USING (TRUE);

DROP POLICY IF EXISTS pol_clasaruta_vis_sel ON clasifica_ruta;
CREATE POLICY pol_clasaruta_vis_sel ON clasifica_ruta
    FOR SELECT TO rol_visitante
    USING (fn_rls_ruta_visible_visitante(EstadoRuta, MunicipioRuta, NombreRuta));

DROP POLICY IF EXISTS pol_clasaruta_vis_wr ON clasifica_ruta;
CREATE POLICY pol_clasaruta_vis_wr ON clasifica_ruta
    FOR ALL TO rol_visitante
    USING (fn_rls_ruta_es_del_visitante_actual(EstadoRuta, MunicipioRuta, NombreRuta))
    WITH CHECK (fn_rls_ruta_es_del_visitante_actual(EstadoRuta, MunicipioRuta, NombreRuta));

DROP POLICY IF EXISTS pol_etapa_admin ON etapa;
CREATE POLICY pol_etapa_admin ON etapa
    FOR ALL TO rol_admin USING (TRUE) WITH CHECK (TRUE);

DROP POLICY IF EXISTS pol_etapa_lectura ON etapa;
CREATE POLICY pol_etapa_lectura ON etapa
    FOR SELECT TO rol_guia, rol_comercio, rol_institucion, rol_funcionario
    USING (TRUE);

DROP POLICY IF EXISTS pol_etapa_vis_sel ON etapa;
CREATE POLICY pol_etapa_vis_sel ON etapa
    FOR SELECT TO rol_visitante
    USING (fn_rls_ruta_visible_visitante(NombreEstado, NombreMunicipio, NombreRuta));

DROP POLICY IF EXISTS pol_etapa_vis_wr ON etapa;
CREATE POLICY pol_etapa_vis_wr ON etapa
    FOR ALL TO rol_visitante
    USING (fn_rls_ruta_es_del_visitante_actual(NombreEstado, NombreMunicipio, NombreRuta))
    WITH CHECK (fn_rls_ruta_es_del_visitante_actual(NombreEstado, NombreMunicipio, NombreRuta));

DROP POLICY IF EXISTS pol_transita_admin ON transita;
CREATE POLICY pol_transita_admin ON transita
    FOR ALL TO rol_admin USING (TRUE) WITH CHECK (TRUE);

DROP POLICY IF EXISTS pol_transita_lectura ON transita;
CREATE POLICY pol_transita_lectura ON transita
    FOR SELECT TO rol_guia, rol_comercio, rol_institucion, rol_funcionario
    USING (TRUE);

DROP POLICY IF EXISTS pol_transita_vis_sel ON transita;
CREATE POLICY pol_transita_vis_sel ON transita
    FOR SELECT TO rol_visitante
    USING (fn_rls_ruta_visible_visitante(NombreEstado, NombreMunicipio, NombreRuta));

DROP POLICY IF EXISTS pol_transita_vis_wr ON transita;
CREATE POLICY pol_transita_vis_wr ON transita
    FOR ALL TO rol_visitante
    USING (fn_rls_ruta_es_del_visitante_actual(NombreEstado, NombreMunicipio, NombreRuta))
    WITH CHECK (fn_rls_ruta_es_del_visitante_actual(NombreEstado, NombreMunicipio, NombreRuta));

-- 7.7 MÓDULO B · INCIDENCIA, GESTIONA, PRORROGA y NOTIFICACION
ALTER TABLE incidencia   ENABLE ROW LEVEL SECURITY;
ALTER TABLE gestiona     ENABLE ROW LEVEL SECURITY;
ALTER TABLE prorroga     ENABLE ROW LEVEL SECURITY;
ALTER TABLE notificacion ENABLE ROW LEVEL SECURITY;

-- INCIDENCIA
DROP POLICY IF EXISTS pol_inc_publica ON incidencia;
CREATE POLICY pol_inc_publica ON incidencia
    FOR SELECT TO rol_visitante, rol_guia, rol_comercio
    USING (Estatus IN ('activo', 'resuelto') OR IdUsuarioReporta = fn_app_id_usuario());

DROP POLICY IF EXISTS pol_inc_reportar ON incidencia;
CREATE POLICY pol_inc_reportar ON incidencia
    FOR INSERT TO rol_visitante, rol_guia, rol_funcionario
    WITH CHECK (IdUsuarioReporta = fn_app_id_usuario());

DROP POLICY IF EXISTS pol_inc_gestion_sel ON incidencia;
CREATE POLICY pol_inc_gestion_sel ON incidencia
    FOR SELECT TO rol_admin, rol_institucion, rol_funcionario
    USING (TRUE);

DROP POLICY IF EXISTS pol_inc_func_upd ON incidencia;
CREATE POLICY pol_inc_func_upd ON incidencia
    FOR UPDATE TO rol_funcionario
    USING (Estatus = 'preliminar' OR fn_rls_incidencia_de_institucion(NumeroReporte))
    WITH CHECK (TRUE);

-- GESTIONA (funcionario solo ve las de su institución y solo modifica las suyas)
DROP POLICY IF EXISTS pol_gest_admin_inst ON gestiona;
CREATE POLICY pol_gest_admin_inst ON gestiona
    FOR SELECT TO rol_admin, rol_institucion
    USING (TRUE);

DROP POLICY IF EXISTS pol_gest_func_sel ON gestiona;
CREATE POLICY pol_gest_func_sel ON gestiona
    FOR SELECT TO rol_funcionario
    USING (fn_rls_es_funcionario_misma_institucion(CedulaFuncionario));

DROP POLICY IF EXISTS pol_gest_func_ins ON gestiona;
CREATE POLICY pol_gest_func_ins ON gestiona
    FOR INSERT TO rol_funcionario
    WITH CHECK (CedulaFuncionario = fn_rls_cedula_funcionario_actual());

DROP POLICY IF EXISTS pol_gest_func_upd ON gestiona;
CREATE POLICY pol_gest_func_upd ON gestiona
    FOR UPDATE TO rol_funcionario
    USING (CedulaFuncionario = fn_rls_cedula_funcionario_actual())
    WITH CHECK (CedulaFuncionario = fn_rls_cedula_funcionario_actual());

-- PRORROGA (solo el funcionario que gestiona la incidencia activa puede prorrogar)
DROP POLICY IF EXISTS pol_pror_sel ON prorroga;
CREATE POLICY pol_pror_sel ON prorroga
    FOR SELECT TO rol_admin, rol_visitante, rol_guia, rol_comercio, rol_institucion, rol_funcionario
    USING (TRUE);

DROP POLICY IF EXISTS pol_pror_func_ins ON prorroga;
CREATE POLICY pol_pror_func_ins ON prorroga
    FOR INSERT TO rol_funcionario
    WITH CHECK (fn_rls_gestiona_incidencia_actual(NumeroReporte));

-- NOTIFICACION (cada usuario solo ve y marca como leídas sus propias notificaciones)
DROP POLICY IF EXISTS pol_notif_propia_sel ON notificacion;
CREATE POLICY pol_notif_propia_sel ON notificacion
    FOR SELECT TO rol_visitante, rol_guia, rol_comercio, rol_institucion, rol_funcionario
    USING (IdUsuario = fn_app_id_usuario());

DROP POLICY IF EXISTS pol_notif_propia_upd ON notificacion;
CREATE POLICY pol_notif_propia_upd ON notificacion
    FOR UPDATE TO rol_visitante, rol_guia, rol_comercio, rol_institucion, rol_funcionario
    USING (IdUsuario = fn_app_id_usuario())
    WITH CHECK (IdUsuario = fn_app_id_usuario());

DROP POLICY IF EXISTS pol_notif_admin ON notificacion;
CREATE POLICY pol_notif_admin ON notificacion
    FOR ALL TO rol_admin USING (TRUE) WITH CHECK (TRUE);

-- 7.8 MÓDULO C · GUIA, COMERCIO, INSTITUCION, FUNCIONARIO, SERVICIO, EXPERIENCIA, CREDENCIAL
ALTER TABLE guia              ENABLE ROW LEVEL SECURITY;
ALTER TABLE guia_idioma       ENABLE ROW LEVEL SECURITY;
ALTER TABLE guia_especialidad ENABLE ROW LEVEL SECURITY;
ALTER TABLE adscrito_a        ENABLE ROW LEVEL SECURITY;
ALTER TABLE comercio          ENABLE ROW LEVEL SECURITY;
ALTER TABLE institucion       ENABLE ROW LEVEL SECURITY;
ALTER TABLE funcionario       ENABLE ROW LEVEL SECURITY;
ALTER TABLE servicio          ENABLE ROW LEVEL SECURITY;
ALTER TABLE experiencia       ENABLE ROW LEVEL SECURITY;
ALTER TABLE incluye_hito      ENABLE ROW LEVEL SECURITY;
ALTER TABLE incluye_servicio  ENABLE ROW LEVEL SECURITY;
ALTER TABLE credencial        ENABLE ROW LEVEL SECURITY;

-- GUIA y sus tablas hijas (catálogo visible; solo cada guía edita lo suyo)
DROP POLICY IF EXISTS pol_guia_sel ON guia;
CREATE POLICY pol_guia_sel ON guia
    FOR SELECT TO rol_admin, rol_visitante, rol_guia, rol_comercio, rol_institucion, rol_funcionario
    USING (TRUE);

DROP POLICY IF EXISTS pol_guia_upd ON guia;
CREATE POLICY pol_guia_upd ON guia
    FOR UPDATE TO rol_guia
    USING (IdUsuario = fn_app_id_usuario())
    WITH CHECK (IdUsuario = fn_app_id_usuario());

DROP POLICY IF EXISTS pol_gidi_sel ON guia_idioma;
CREATE POLICY pol_gidi_sel ON guia_idioma
    FOR SELECT TO rol_admin, rol_visitante, rol_guia, rol_comercio, rol_institucion, rol_funcionario
    USING (TRUE);

DROP POLICY IF EXISTS pol_gidi_wr ON guia_idioma;
CREATE POLICY pol_gidi_wr ON guia_idioma
    FOR ALL TO rol_guia
    USING (fn_rls_es_guia_actual(NumeroRTN, CodigoLicencia))
    WITH CHECK (fn_rls_es_guia_actual(NumeroRTN, CodigoLicencia));

DROP POLICY IF EXISTS pol_gesp_sel ON guia_especialidad;
CREATE POLICY pol_gesp_sel ON guia_especialidad
    FOR SELECT TO rol_admin, rol_visitante, rol_guia, rol_comercio, rol_institucion, rol_funcionario
    USING (TRUE);

DROP POLICY IF EXISTS pol_gesp_wr ON guia_especialidad;
CREATE POLICY pol_gesp_wr ON guia_especialidad
    FOR ALL TO rol_guia
    USING (fn_rls_es_guia_actual(NumeroRTN, CodigoLicencia))
    WITH CHECK (fn_rls_es_guia_actual(NumeroRTN, CodigoLicencia));

DROP POLICY IF EXISTS pol_adsc_sel ON adscrito_a;
CREATE POLICY pol_adsc_sel ON adscrito_a
    FOR SELECT TO rol_admin, rol_visitante, rol_guia, rol_comercio, rol_institucion, rol_funcionario
    USING (TRUE);

DROP POLICY IF EXISTS pol_adsc_wr ON adscrito_a;
CREATE POLICY pol_adsc_wr ON adscrito_a
    FOR ALL TO rol_guia
    USING (fn_rls_es_guia_actual(NumeroRTN, CodigoLicencia))
    WITH CHECK (fn_rls_es_guia_actual(NumeroRTN, CodigoLicencia));

-- COMERCIO (rol_comercio solo ve y edita SU fila, protegiendo CuentaBancaria;
--           el resto solo puede leer columnas públicas sin CuentaBancaria)
DROP POLICY IF EXISTS pol_comercio_propio ON comercio;
CREATE POLICY pol_comercio_propio ON comercio
    FOR ALL TO rol_comercio
    USING (IdUsuario = fn_app_id_usuario())
    WITH CHECK (IdUsuario = fn_app_id_usuario());

DROP POLICY IF EXISTS pol_comercio_publico ON comercio;
CREATE POLICY pol_comercio_publico ON comercio
    FOR SELECT TO rol_admin, rol_visitante, rol_guia, rol_institucion, rol_funcionario
    USING (TRUE);

-- INSTITUCION y FUNCIONARIO
DROP POLICY IF EXISTS pol_inst_sel ON institucion;
CREATE POLICY pol_inst_sel ON institucion
    FOR SELECT TO rol_admin, rol_visitante, rol_guia, rol_comercio, rol_institucion, rol_funcionario
    USING (TRUE);

DROP POLICY IF EXISTS pol_inst_upd ON institucion;
CREATE POLICY pol_inst_upd ON institucion
    FOR UPDATE TO rol_institucion
    USING (IdUsuario = fn_app_id_usuario())
    WITH CHECK (IdUsuario = fn_app_id_usuario());

DROP POLICY IF EXISTS pol_func_admin ON funcionario;
CREATE POLICY pol_func_admin ON funcionario
    FOR SELECT TO rol_admin
    USING (TRUE);

DROP POLICY IF EXISTS pol_func_inst ON funcionario;
CREATE POLICY pol_func_inst ON funcionario
    FOR ALL TO rol_institucion
    USING (RIFInstitucion = fn_rls_rif_institucion_actual())
    WITH CHECK (RIFInstitucion = fn_rls_rif_institucion_actual());

DROP POLICY IF EXISTS pol_func_misma_inst_sel ON funcionario;
CREATE POLICY pol_func_misma_inst_sel ON funcionario
    FOR SELECT TO rol_funcionario
    USING (RIFInstitucion = fn_rls_rif_institucion_actual());

DROP POLICY IF EXISTS pol_func_propio_upd ON funcionario;
CREATE POLICY pol_func_propio_upd ON funcionario
    FOR UPDATE TO rol_funcionario
    USING (IdUsuario = fn_app_id_usuario())
    WITH CHECK (IdUsuario = fn_app_id_usuario());

-- SERVICIO (catálogo visible; cada oferente solo crea/edita/borra sus propios servicios)
DROP POLICY IF EXISTS pol_serv_sel ON servicio;
CREATE POLICY pol_serv_sel ON servicio
    FOR SELECT TO rol_admin, rol_visitante, rol_guia, rol_comercio, rol_institucion, rol_funcionario
    USING (TRUE);

DROP POLICY IF EXISTS pol_serv_wr ON servicio;
CREATE POLICY pol_serv_wr ON servicio
    FOR ALL TO rol_guia, rol_comercio, rol_institucion
    USING (IdUsuarioOferente = fn_app_id_usuario())
    WITH CHECK (IdUsuarioOferente = fn_app_id_usuario());

-- EXPERIENCIA, INCLUYE_HITO e INCLUYE_SERVICIO
DROP POLICY IF EXISTS pol_exp_sel ON experiencia;
CREATE POLICY pol_exp_sel ON experiencia
    FOR SELECT TO rol_admin, rol_visitante, rol_guia, rol_comercio, rol_institucion, rol_funcionario
    USING (TRUE);

DROP POLICY IF EXISTS pol_exp_comercio_wr ON experiencia;
CREATE POLICY pol_exp_comercio_wr ON experiencia
    FOR ALL TO rol_comercio
    USING (fn_rls_es_comercio_actual(RIFComercio))
    WITH CHECK (fn_rls_es_comercio_actual(RIFComercio));

DROP POLICY IF EXISTS pol_exp_guia_wr ON experiencia;
CREATE POLICY pol_exp_guia_wr ON experiencia
    FOR ALL TO rol_guia
    USING (fn_rls_es_guia_actual(NumeroRTN, CodigoLicencia))
    WITH CHECK (fn_rls_es_guia_actual(NumeroRTN, CodigoLicencia));

DROP POLICY IF EXISTS pol_inchito_sel ON incluye_hito;
CREATE POLICY pol_inchito_sel ON incluye_hito
    FOR SELECT TO rol_admin, rol_visitante, rol_guia, rol_comercio, rol_institucion, rol_funcionario
    USING (TRUE);

DROP POLICY IF EXISTS pol_inchito_wr ON incluye_hito;
CREATE POLICY pol_inchito_wr ON incluye_hito
    FOR ALL TO rol_comercio, rol_guia
    USING (fn_rls_experiencia_es_propia(Titulo, FechaActivacion))
    WITH CHECK (fn_rls_experiencia_es_propia(Titulo, FechaActivacion));

DROP POLICY IF EXISTS pol_incserv_sel ON incluye_servicio;
CREATE POLICY pol_incserv_sel ON incluye_servicio
    FOR SELECT TO rol_admin, rol_visitante, rol_guia, rol_comercio, rol_institucion, rol_funcionario
    USING (TRUE);

DROP POLICY IF EXISTS pol_incserv_wr ON incluye_servicio;
CREATE POLICY pol_incserv_wr ON incluye_servicio
    FOR ALL TO rol_comercio, rol_guia
    USING (fn_rls_experiencia_es_propia(Titulo, FechaActivacion))
    WITH CHECK (fn_rls_experiencia_es_propia(Titulo, FechaActivacion));

-- CREDENCIAL (visitante solo las suyas; comercio/guía solo las que validan o de sus servicios)
DROP POLICY IF EXISTS pol_cred_visitante ON credencial;
CREATE POLICY pol_cred_visitante ON credencial
    FOR ALL TO rol_visitante
    USING (fn_rls_es_visitante_actual(TipoDocumento, NumeroDocumento))
    WITH CHECK (fn_rls_es_visitante_actual(TipoDocumento, NumeroDocumento));

DROP POLICY IF EXISTS pol_cred_validador_sel ON credencial;
CREATE POLICY pol_cred_validador_sel ON credencial
    FOR SELECT TO rol_guia, rol_comercio
    USING (IdUsuarioValidador = fn_app_id_usuario() OR fn_rls_servicio_es_propio(CodigoServicio));

DROP POLICY IF EXISTS pol_cred_validador_upd ON credencial;
CREATE POLICY pol_cred_validador_upd ON credencial
    FOR UPDATE TO rol_guia, rol_comercio
    USING (IdUsuarioValidador = fn_app_id_usuario())
    WITH CHECK (IdUsuarioValidador = fn_app_id_usuario());

DROP POLICY IF EXISTS pol_cred_gestion ON credencial;
CREATE POLICY pol_cred_gestion ON credencial
    FOR SELECT TO rol_admin, rol_institucion, rol_funcionario
    USING (TRUE);


-- ############################################################################
-- SECCIÓN 8 · VERIFICACIÓN AUTOMÁTICA DE LA SEGURIDAD (CAPAS 2 Y 3)
-- Resultados esperados al ejecutar este archivo en Supabase:
--   roles_creados        = 8  (7 roles funcionales + app_rutas)
--   triggers_auditoria   = 46 (uno por cada tabla del modelo A + B + C)
--   tablas_con_rls       >= 25
--   cuentas_sistema      = 2  (admin y auditor)
-- ############################################################################

SELECT
    (SELECT count(*) FROM pg_roles
      WHERE rolname IN ('app_rutas', 'rol_admin', 'rol_visitante', 'rol_guia',
                        'rol_comercio', 'rol_institucion', 'rol_funcionario', 'rol_auditor')) AS roles_creados,
    (SELECT count(*) FROM pg_trigger t
       JOIN pg_class c ON c.oid = t.tgrelid
      WHERE t.tgname = 'trg_auditoria'
        AND c.relnamespace = 'public'::regnamespace
        AND NOT t.tgisinternal) AS triggers_auditoria,
    (SELECT count(*) FROM pg_class
      WHERE relnamespace = 'public'::regnamespace
        AND relkind = 'r'
        AND relrowsecurity = TRUE) AS tablas_con_rls,
    (SELECT count(*) FROM cuenta_sistema WHERE Activo = TRUE) AS cuentas_sistema;
