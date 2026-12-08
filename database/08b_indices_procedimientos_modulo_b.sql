-- =============================================================================
-- RutasVenezuela · Segunda entrega · Grupo 5 · NRC 17392
-- 08b_indices_procedimientos_modulo_b.sql — Índices y Procedimientos del Módulo B
-- Autoría: Aaron Rojas
--
-- Contenido:
--   8B.1  Índices secundarios sobre FKs y filtros frecuentes del Módulo B.
--   8B.2  Dos procedimientos almacenados (CREATE PROCEDURE):
--           1) sp_notificar_afectados_incidencia · VA-B-01 (cursor explícito)
--           2) sp_registrar_prorroga_incidencia  · REQ-B-08 / VA-B-01
--   8B.3  Privilegios DCL (REVOKE/GRANT EXECUTE).
--
-- Cuándo ejecutarlo: DESPUÉS de 07_seguridad.sql. Es re-ejecutable
-- (CREATE INDEX IF NOT EXISTS, CREATE OR REPLACE PROCEDURE) y no modifica datos.
-- =============================================================================


-- =============================================================================
-- 8B.1 ÍNDICES SECUNDARIOS DEL MÓDULO B
-- PostgreSQL indexa automáticamente las PK y UNIQUE, pero no las FK ni los
-- filtros frecuentes usados por consultas (CON-02/03/06), reportes (REP-B-01..04)
-- y políticas RLS.
-- =============================================================================

-- (1) y (2) FKs de TRAMO hacia NODO_VIAL (continuidad vial y cálculo de desnivel).
CREATE INDEX IF NOT EXISTS idx_tramo_nodo_inicio
    ON tramo (CodigoNodoInicio);
CREATE INDEX IF NOT EXISTS idx_tramo_nodo_fin
    ON tramo (CodigoNodoFin);

-- (3) FK de RUTA_DINAMICA hacia VISITANTE (consultas "mis rutas" y RLS).
CREATE INDEX IF NOT EXISTS idx_ruta_dinamica_visitante
    ON ruta_dinamica (TipoDocumento, NumeroDocumento);

-- (4) Búsqueda de rutas por categoría (CON-02 y REP-B-04).
CREATE INDEX IF NOT EXISTS idx_clasifica_ruta_categoria
    ON clasifica_ruta (NombreCategoria);

-- (5) y (6) FKs de ETAPA hacia HITO y PARADA (CON-01, CON-06 y alertas por hito).
CREATE INDEX IF NOT EXISTS idx_etapa_hito
    ON etapa (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito)
    WHERE NombreHito IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_etapa_parada
    ON etapa (CodigoParada)
    WHERE CodigoParada IS NOT NULL;

-- (7) FK de TRANSITA hacia TRAMO (REP-B-01, REP-B-02 y alertas por tramo).
CREATE INDEX IF NOT EXISTS idx_transita_tramo
    ON transita (CodigoVia, NumeroTramo);

-- (8) FK de ASOCIADA_A hacia TRAMO (CON-06 y DisponibleTransbordo).
CREATE INDEX IF NOT EXISTS idx_asociada_a_tramo
    ON asociada_a (CodigoVia, NumeroTramo);

-- (9) FK de CERCANA_A hacia HITO (CON-06 y accesibilidad VA-B-03).
CREATE INDEX IF NOT EXISTS idx_cercana_a_hito
    ON cercana_a (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito);

-- (10) y (11) Incidencias activas por tramo y por hito (índices parciales).
CREATE INDEX IF NOT EXISTS idx_incidencia_tramo_activa
    ON incidencia (CodigoVia, NumeroTramo)
    WHERE Estatus = 'activo' AND CodigoVia IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_incidencia_hito_activa
    ON incidencia (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito)
    WHERE Estatus = 'activo' AND NombreHito IS NOT NULL;

-- (12) Bandeja de notificaciones por usuario priorizando las no leídas (VA-B-01).
CREATE INDEX IF NOT EXISTS idx_notificacion_usuario_lectura
    ON notificacion (IdUsuario, EstatusLectura, FechaHoraEmision DESC);


-- =============================================================================
-- 8B.2 PROCEDIMIENTOS ALMACENADOS DEL MÓDULO B (2 PROCEDIMIENTOS)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 8B.2.1 sp_notificar_afectados_incidencia · VA-B-01 (cursor explícito)
-- Dada una incidencia ACTIVA (sobre un hito o sobre un tramo), recorre con un
-- cursor explícito a los visitantes afectados —quienes tienen un recorrido
-- 'en curso' o crearon una ruta dinámica que pasa por ese hito/tramo— y les
-- inserta una notificación consolidada indicando las rutas afectadas.
--
-- Uso:
--   CALL sp_notificar_afectados_incidencia(1);
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_notificar_afectados_incidencia(
    IN    p_numero_reporte INTEGER,
    INOUT p_notificados    INTEGER DEFAULT 0
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    r_inc        incidencia%ROWTYPE;
    v_idusuario  visitante.IdUsuario%TYPE;
    v_rutas      TEXT;
    v_tipo_notif notificacion.TipoNotificacion%TYPE;
    v_titulo     notificacion.Titulo%TYPE;
    v_objeto     TEXT;

    -- Cursor explícito: visitantes únicos afectados por el hito o tramo de la incidencia
    c_afectados CURSOR FOR
        WITH rutas_afectadas AS (
            -- Si la incidencia afecta un hito, buscamos rutas que lo tengan como etapa
            SELECT DISTINCT e.NombreEstado, e.NombreMunicipio, e.NombreRuta
              FROM etapa e
             WHERE r_inc.NombreHito IS NOT NULL
               AND e.EstadoHito    = r_inc.EstadoHito
               AND e.MunicipioHito = r_inc.MunicipioHito
               AND e.ParroquiaHito = r_inc.ParroquiaHito
               AND e.NombreHito    = r_inc.NombreHito
            UNION
            -- Si la incidencia afecta un tramo, buscamos rutas que lo transiten
            SELECT DISTINCT tr.NombreEstado, tr.NombreMunicipio, tr.NombreRuta
              FROM transita tr
             WHERE r_inc.CodigoVia IS NOT NULL
               AND tr.CodigoVia   = r_inc.CodigoVia
               AND tr.NumeroTramo = r_inc.NumeroTramo
        ),
        visitantes_afectados AS (
            -- Visitantes con recorrido en curso en alguna ruta afectada
            SELECT rec.TipoDocumento, rec.NumeroDocumento, ra.NombreRuta
              FROM recorrido rec
              JOIN rutas_afectadas ra
                ON ra.NombreEstado    = rec.EstadoRuta
               AND ra.NombreMunicipio = rec.MunicipioRuta
               AND ra.NombreRuta      = rec.NombreRuta
             WHERE rec.Estatus = 'en curso'
            UNION
            -- Visitantes creadores de rutas dinámicas afectadas
            SELECT rd.TipoDocumento, rd.NumeroDocumento, ra.NombreRuta
              FROM ruta_dinamica rd
              JOIN rutas_afectadas ra
                ON ra.NombreEstado    = rd.NombreEstado
               AND ra.NombreMunicipio = rd.NombreMunicipio
               AND ra.NombreRuta      = rd.NombreRuta
        )
        SELECT v.IdUsuario,
               string_agg(DISTINCT va.NombreRuta, ', ' ORDER BY va.NombreRuta) AS rutas
          FROM visitantes_afectados va
          JOIN visitante v
            ON v.TipoDocumento   = va.TipoDocumento
           AND v.NumeroDocumento = va.NumeroDocumento
         GROUP BY v.IdUsuario
         ORDER BY v.IdUsuario;
BEGIN
    p_notificados := 0;

    -- 1 · Verificar que la incidencia exista y esté activa
    SELECT * INTO r_inc
      FROM incidencia
     WHERE NumeroReporte = p_numero_reporte;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'VA-B-01: la incidencia #% no existe.', p_numero_reporte;
    END IF;

    IF r_inc.Estatus <> 'activo' THEN
        RAISE EXCEPTION 'VA-B-01: solo se notifican afectados de incidencias activas (la #% está «%»).',
            p_numero_reporte, r_inc.Estatus;
    END IF;

    -- 2 · Preparar tipo y título según el objeto afectado
    IF r_inc.NombreHito IS NOT NULL THEN
        v_tipo_notif := 'hito_cerrado';
        v_objeto     := 'el hito «' || r_inc.NombreHito || '»';
        v_titulo     := left('Alerta en hito: ' || r_inc.NombreHito, 120);
    ELSE
        v_tipo_notif := 'obstáculo_ruta';
        v_objeto     := 'el tramo ' || r_inc.CodigoVia || ' #' || r_inc.NumeroTramo;
        v_titulo     := left('Obstáculo vial en ' || r_inc.CodigoVia || ' (Tramo ' || r_inc.NumeroTramo || ')', 120);
    END IF;

    -- 3 · Recorrer afectados con cursor explícito y emitir una alerta por visitante
    BEGIN
        OPEN c_afectados;
        LOOP
            FETCH c_afectados INTO v_idusuario, v_rutas;
            EXIT WHEN NOT FOUND;

            INSERT INTO notificacion (Titulo, Mensaje, TipoNotificacion, IdUsuario)
            VALUES (
                v_titulo,
                'Incidencia #' || r_inc.NumeroReporte || ' [' || r_inc.Severidad || '] en ' || v_objeto
                    || '. Rutas afectadas: ' || v_rutas || '. Detalle: ' || r_inc.Narrativa,
                v_tipo_notif,
                v_idusuario
            );

            p_notificados := p_notificados + 1;
        END LOOP;
        CLOSE c_afectados;
    EXCEPTION
        WHEN OTHERS THEN
            RAISE EXCEPTION 'VA-B-01: no se pudieron emitir las notificaciones de la incidencia #%. Causa: %',
                p_numero_reporte, SQLERRM;
    END;

    RAISE NOTICE 'VA-B-01: % visitante(s) notificado(s) por la incidencia #%.', p_notificados, p_numero_reporte;
END;
$$;
COMMENT ON PROCEDURE sp_notificar_afectados_incidencia(INTEGER, INTEGER) IS
    'VA-B-01 · Notifica con cursor explícito a visitantes afectados por una incidencia activa · Autoría: Aaron Rojas';


-- -----------------------------------------------------------------------------
-- 8B.2.2 sp_registrar_prorroga_incidencia · REQ-B-08 / VA-B-01
-- Registra una prórroga para una incidencia activa (el trigger fn_gestionar_prorroga
-- valida RE-18 y calcula el número correlativo) y envía automáticamente una
-- notificación al usuario reportante informando la nueva fecha estimada.
--
-- Uso:
--   CALL sp_registrar_prorroga_incidencia(1, TIMESTAMP '2026-12-30 18:00:00',
--        'Extensión por trabajos adicionales de drenaje.');
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_registrar_prorroga_incidencia(
    IN    p_numero_reporte INTEGER,
    IN    p_nueva_fecha    TIMESTAMP,
    IN    p_justificacion  TEXT,
    INOUT p_num_prorroga   INTEGER DEFAULT NULL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    r_inc        incidencia%ROWTYPE;
    v_tipo_notif notificacion.TipoNotificacion%TYPE;
    v_titulo     notificacion.Titulo%TYPE;
BEGIN
    IF p_justificacion IS NULL OR length(trim(p_justificacion)) = 0 THEN
        RAISE EXCEPTION 'REQ-B-08: debe indicar una justificación para registrar la prórroga.';
    END IF;

    SELECT * INTO r_inc
      FROM incidencia
     WHERE NumeroReporte = p_numero_reporte;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'REQ-B-08: la incidencia #% no existe.', p_numero_reporte;
    END IF;

    -- 1 · Insertar la prórroga (el trigger BEFORE INSERT valida estado activo,
    --     fecha estrictamente creciente RE-18 y asigna NumeroProrroga correlativo)
    INSERT INTO prorroga (NumeroReporte, NumeroProrroga, NuevaFechaResolucion, Justificacion)
    VALUES (p_numero_reporte, 1, p_nueva_fecha, trim(p_justificacion))
    RETURNING NumeroProrroga INTO p_num_prorroga;

    -- 2 · Notificar al usuario reportante sobre la nueva fecha estimada
    IF r_inc.NombreHito IS NOT NULL THEN
        v_tipo_notif := 'hito_cerrado';
    ELSE
        v_tipo_notif := 'obstáculo_ruta';
    END IF;

    v_titulo := left('Prórroga #' || p_num_prorroga || ' en incidencia #' || p_numero_reporte, 120);

    INSERT INTO notificacion (Titulo, Mensaje, TipoNotificacion, IdUsuario)
    VALUES (
        v_titulo,
        'La fecha estimada de resolución de la incidencia #' || p_numero_reporte
            || ' se extendió al ' || to_char(p_nueva_fecha, 'DD/MM/YYYY HH24:MI')
            || '. Motivo: ' || trim(p_justificacion),
        v_tipo_notif,
        r_inc.IdUsuarioReporta
    );

    RAISE NOTICE 'REQ-B-08: prórroga #% registrada para la incidencia #% y notificada al reportante.',
        p_num_prorroga, p_numero_reporte;
END;
$$;
COMMENT ON PROCEDURE sp_registrar_prorroga_incidencia(INTEGER, TIMESTAMP, TEXT, INTEGER) IS
    'REQ-B-08 / VA-B-01 · Registra prórroga de incidencia activa y notifica al reportante · Autoría: Aaron Rojas';


-- =============================================================================
-- 8B.3 PRIVILEGIOS DCL SOBRE LOS PROCEDIMIENTOS
-- Solo funcionarios y administradores pueden ejecutar ambos procedimientos.
-- =============================================================================
REVOKE ALL ON PROCEDURE sp_notificar_afectados_incidencia(INTEGER, INTEGER) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_registrar_prorroga_incidencia(INTEGER, TIMESTAMP, TEXT, INTEGER) FROM PUBLIC;

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_funcionario') THEN
        GRANT EXECUTE ON PROCEDURE sp_notificar_afectados_incidencia(INTEGER, INTEGER)
            TO rol_funcionario, rol_admin;
        GRANT EXECUTE ON PROCEDURE sp_registrar_prorroga_incidencia(INTEGER, TIMESTAMP, TEXT, INTEGER)
            TO rol_funcionario, rol_admin;
    END IF;
END $$;


-- =============================================================================
-- VERIFICACIÓN · debe mostrar 12 índices y 2 procedimientos
-- =============================================================================
SELECT
    (SELECT count(*) FROM pg_indexes
      WHERE schemaname = 'public' AND indexname IN (
        'idx_tramo_nodo_inicio', 'idx_tramo_nodo_fin', 'idx_ruta_dinamica_visitante',
        'idx_clasifica_ruta_categoria', 'idx_etapa_hito', 'idx_etapa_parada',
        'idx_transita_tramo', 'idx_asociada_a_tramo', 'idx_cercana_a_hito',
        'idx_incidencia_tramo_activa', 'idx_incidencia_hito_activa',
        'idx_notificacion_usuario_lectura'))                               AS indices_modulo_b,
    (SELECT count(*) FROM pg_proc
      WHERE prokind = 'p' AND proname IN (
        'sp_notificar_afectados_incidencia',
        'sp_registrar_prorroga_incidencia'))                               AS procedimientos_modulo_b;


-- =============================================================================
-- PRUEBA RÁPIDA EN SUPABASE (opcional, ejecutar aparte; no altera datos)
-- -----------------------------------------------------------------------------
-- BEGIN;
--     CALL sp_notificar_afectados_incidencia(
--         (SELECT NumeroReporte FROM incidencia WHERE Estatus = 'activo' ORDER BY NumeroReporte LIMIT 1)
--     );
--     CALL sp_registrar_prorroga_incidencia(
--         (SELECT NumeroReporte FROM incidencia WHERE Estatus = 'activo' ORDER BY NumeroReporte LIMIT 1),
--         TIMESTAMP '2027-06-30 18:00:00',
--         'Prueba controlada de prórroga desde procedimiento almacenado.'
--     );
-- ROLLBACK;
-- =============================================================================
