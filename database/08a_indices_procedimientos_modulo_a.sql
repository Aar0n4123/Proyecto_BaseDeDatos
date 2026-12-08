-- =============================================================================
-- RutasVenezuela · Segunda entrega · Grupo 5 · UCAB · NRC 17392
-- 08a_indices_procedimientos_modulo_a.sql — Diseño físico y PL/SQL avanzado del Módulo A
-- Autoría: Stephany Trias
--
-- Contenido:
--   8A.1  Índices secundarios del Módulo A (claves foráneas y búsquedas frecuentes).
--   8A.2  Procedimiento almacenado con CURSOR EXPLÍCITO (DECLARE · OPEN · FETCH ·
--         EXIT WHEN · CLOSE), %TYPE, %ROWTYPE, FOR UPDATE / WHERE CURRENT OF y EXCEPTION.
--   8A.3  Nomenclatura nemónica de restricciones del Módulo A (PK_, AK_, FK_, DOM_, EXP_).
--
-- Cuándo correrlo: DESPUÉS del 07_seguridad.sql. Es re-ejecutable (IF NOT EXISTS,
-- CREATE OR REPLACE y renombres condicionados). No borra ni modifica datos válidos.
-- =============================================================================


-- =============================================================================
-- 8A.1 ÍNDICES SECUNDARIOS DEL MÓDULO A
-- =============================================================================

-- (1) Búsqueda de hitos por categoría (CON-01, VA-A-03, REP-A-01).
--     La PK de clasifica_hito empieza por el hito, no por NombreCategoria.
CREATE INDEX IF NOT EXISTS idx_clasifica_hito_categoria
    ON clasifica_hito (NombreCategoria);

-- (2) Búsqueda de eventos por hito sede (CON-01, VA-A-02, REP-A-04).
--     La PK de se_celebra_en empieza por CodigoEvento.
CREATE INDEX IF NOT EXISTS idx_se_celebra_en_hito
    ON se_celebra_en (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito);

-- (3) Índice parcial para recorridos «en curso» (VA-A-01 y sp_cerrar_recorridos_inactivos).
--     Solo indexa las filas activas que necesitan monitoreo o cierre por inactividad.
CREATE INDEX IF NOT EXISTS idx_recorrido_en_curso
    ON recorrido (FechaHoraInicio)
    WHERE Estatus = 'en curso';

-- (4) FK de recorrido hacia ruta (REP-A-05, RR-A-08).
CREATE INDEX IF NOT EXISTS idx_recorrido_ruta
    ON recorrido (EstadoRuta, MunicipioRuta, NombreRuta);

-- (5) FK de visita hacia hito (REP-A-03, RR-A-08).
CREATE INDEX IF NOT EXISTS idx_visita_hito
    ON visita (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito);

-- (6) y (7) FK de evaluacion hacia ruta y hacia hito (CON-04, REP-A-02).
CREATE INDEX IF NOT EXISTS idx_evaluacion_ruta
    ON evaluacion (EstadoRuta, MunicipioRuta, NombreRuta)
    WHERE NombreRuta IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_evaluacion_hito
    ON evaluacion (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito)
    WHERE NombreHito IS NOT NULL;

-- (8) FK de evaluacion hacia visitante (v_evaluacion_verificada).
CREATE INDEX IF NOT EXISTS idx_evaluacion_visitante
    ON evaluacion (TipoDocumento, NumeroDocumento);


-- =============================================================================
-- 8A.2 PROCEDIMIENTO ALMACENADO CON CURSOR EXPLÍCITO (MÓDULO A)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- sp_cerrar_recorridos_inactivos
-- Recorre uno por uno los recorridos que permanecen en estatus «en curso» por
-- más de p_horas_limite horas (por defecto 24 h), los marca como «abandonado»
-- fijando su FechaHoraFin (cumpliendo el CHECK RR-A-10 y el trigger REQ-A-08)
-- y envía una notificación al visitante.
--   · Cursor explícito con parámetro y FOR UPDATE: bloquea cada recorrido leído.
--   · UPDATE ... WHERE CURRENT OF: actualiza exactamente la fila del cursor.
--   · %ROWTYPE para la fila completa y %TYPE para el IdUsuario del visitante.
--   · EXCEPTION: si ocurre un error, revierte todo el lote de forma atómica.
--
-- Uso: CALL sp_cerrar_recorridos_inactivos();
--      CALL sp_cerrar_recorridos_inactivos(12);
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_cerrar_recorridos_inactivos(
    IN    p_horas_limite INTEGER DEFAULT 24,
    INOUT p_cerrados     INTEGER DEFAULT 0
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    c_inactivos CURSOR (p_limite TIMESTAMP) FOR
        SELECT *
        FROM recorrido
        WHERE Estatus = 'en curso'
          AND FechaHoraInicio < p_limite
        ORDER BY FechaHoraInicio
        FOR UPDATE;
    r_recorrido  recorrido%ROWTYPE;
    v_idusuario  visitante.IdUsuario%TYPE;
    v_corte      TIMESTAMP;
BEGIN
    IF p_horas_limite IS NULL OR p_horas_limite <= 0 THEN
        RAISE EXCEPTION 'Módulo A: el límite de horas (%) debe ser mayor que cero.', p_horas_limite;
    END IF;

    p_cerrados := 0;
    v_corte := LOCALTIMESTAMP - make_interval(hours => p_horas_limite);

    BEGIN
        OPEN c_inactivos(v_corte);
        LOOP
            FETCH c_inactivos INTO r_recorrido;
            EXIT WHEN NOT FOUND;

            UPDATE recorrido
            SET Estatus      = 'abandonado',
                FechaHoraFin = GREATEST(LOCALTIMESTAMP, r_recorrido.FechaHoraInicio + INTERVAL '1 minute')
            WHERE CURRENT OF c_inactivos;

            SELECT IdUsuario INTO v_idusuario
            FROM visitante
            WHERE TipoDocumento   = r_recorrido.TipoDocumento
              AND NumeroDocumento = r_recorrido.NumeroDocumento;

            INSERT INTO notificacion (Titulo, Mensaje, TipoNotificacion, IdUsuario)
            VALUES ('Recorrido cerrado por inactividad',
                    'Tu recorrido de la ruta «' || r_recorrido.NombreRuta
                        || '» iniciado el ' || to_char(r_recorrido.FechaHoraInicio, 'DD/MM/YYYY HH24:MI')
                        || ' superó las ' || p_horas_limite || ' horas en curso y se marcó como abandonado.',
                    'obstáculo_ruta',
                    v_idusuario);

            p_cerrados := p_cerrados + 1;
        END LOOP;
        CLOSE c_inactivos;
    EXCEPTION
        WHEN OTHERS THEN
            RAISE EXCEPTION 'Módulo A: no se cerró ningún recorrido (se deshizo el lote). Causa: %',
                SQLERRM;
    END;

    RAISE NOTICE 'Módulo A: % recorrido(s) inactivo(s) cerrado(s) como abandonado.', p_cerrados;
END;
$$;
COMMENT ON PROCEDURE sp_cerrar_recorridos_inactivos(INTEGER, INTEGER) IS
    'Módulo A · Cursor explícito FOR UPDATE + WHERE CURRENT OF + EXCEPTION · Autoría: Stephany Trias';

-- Privilegios sobre el procedimiento (DCL)
REVOKE ALL ON PROCEDURE sp_cerrar_recorridos_inactivos(INTEGER, INTEGER) FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_admin') THEN
        GRANT EXECUTE ON PROCEDURE sp_cerrar_recorridos_inactivos(INTEGER, INTEGER)
            TO rol_admin, rol_funcionario;
    END IF;
END $$;


-- =============================================================================
-- 8A.3 NOMBRES NEMÓNICOS DE LAS RESTRICCIONES DEL MÓDULO A (tema «DDL»)
-- Estándar: PK_<tabla> · AK_<tabla> · FK_<tabla>_<referida>
--           DOM_<tabla>__<columna> · EXP_<tabla>_R_<n>
-- =============================================================================
DO $$
DECLARE
    r RECORD;
    v_hechos INTEGER := 0;
BEGIN
    FOR r IN
        SELECT * FROM (VALUES
        ('estado', 'estado_pkey', 'pk_estado'),
        ('municipio', 'municipio_pkey', 'pk_municipio'),
        ('municipio', 'fk_municipio_estado', 'fk_municipio_estado'),
        ('parroquia', 'parroquia_pkey', 'pk_parroquia'),
        ('parroquia', 'fk_parroquia_municipio', 'fk_parroquia_municipio'),
        ('hito', 'hito_pkey', 'pk_hito'),
        ('hito', 'fk_hito_parroquia', 'fk_hito_parroquia'),
        ('hito', 'hito_estadooperativo_check', 'dom_hito__estadooperativo'),
        ('hito', 'hito_latitud_check', 'dom_hito__latitud'),
        ('hito', 'hito_longitud_check', 'dom_hito__longitud'),
        ('hito', 'hito_elevacion_check', 'dom_hito__elevacion'),
        ('hito', 'hito_alturaenestructura_check', 'dom_hito__alturaenestructura'),
        ('hito_horario_visita', 'hito_horario_visita_pkey', 'pk_hito_horario_visita'),
        ('hito_horario_visita', 'horario_un_horario_por_dia', 'ak_hito_horario_visita'),
        ('hito_horario_visita', 'fk_horario_hito', 'fk_hito_horario_visita_hito'),
        ('hito_horario_visita', 'horario_diasemana_check', 'dom_hito_horario_visita__diasemana'),
        ('hito_horario_visita', 'horario_apertura_cierre_check', 'exp_hito_horario_visita_r_1'),
        ('categoria', 'categoria_pkey', 'pk_categoria'),
        ('clasifica_hito', 'clasifica_hito_pkey', 'pk_clasifica_hito'),
        ('clasifica_hito', 'fk_clasificahito_hito', 'fk_clasifica_hito_hito'),
        ('clasifica_hito', 'fk_clasificahito_categoria', 'fk_clasifica_hito_categoria'),
        ('evento', 'evento_pkey', 'pk_evento'),
        ('evento', 'evento_fechas_check', 'exp_evento_r_1'),
        ('se_celebra_en', 'se_celebra_en_pkey', 'pk_se_celebra_en'),
        ('se_celebra_en', 'fk_celebra_evento', 'fk_se_celebra_en_evento'),
        ('se_celebra_en', 'fk_celebra_hito', 'fk_se_celebra_en_hito'),
        ('anclaje_ra', 'anclaje_ra_pkey', 'pk_anclaje_ra'),
        ('anclaje_ra', 'fk_anclaje_hito', 'fk_anclaje_ra_hito'),
        ('anclaje_ra', 'anclaje_numero_check', 'dom_anclaje_ra__numeroanclaje'),
        ('anclaje_ra', 'anclaje_radio_check', 'dom_anclaje_ra__radioactivacion'),
        ('anclaje_ra', 'anclaje_escala_check', 'dom_anclaje_ra__escala'),
        ('anclaje_ra', 'anclaje_latitud_check', 'dom_anclaje_ra__latitud'),
        ('anclaje_ra', 'anclaje_longitud_check', 'dom_anclaje_ra__longitud'),
        ('anclaje_ra', 'anclaje_altitud_check', 'dom_anclaje_ra__altitudsuelo'),
        ('anclaje_ra', 'anclaje_azimut_check', 'dom_anclaje_ra__azimut'),
        ('anclaje_ra', 'anclaje_inclinacion_check', 'dom_anclaje_ra__inclinacion'),
        ('anclaje_ra', 'anclaje_rotacion_check', 'dom_anclaje_ra__rotacion'),
        ('recorrido', 'recorrido_pkey', 'pk_recorrido'),
        ('recorrido', 'fk_recorrido_visitante', 'fk_recorrido_visitante'),
        ('recorrido', 'fk_recorrido_ruta', 'fk_recorrido_ruta'),
        ('recorrido', 'recorrido_estatus_check', 'dom_recorrido__estatus'),
        ('recorrido', 'recorrido_fin_check', 'exp_recorrido_r_1'),
        ('visita', 'visita_pkey', 'pk_visita'),
        ('visita', 'fk_visita_hito', 'fk_visita_hito'),
        ('visita', 'fk_visita_visitante', 'fk_visita_visitante'),
        ('evaluacion', 'evaluacion_pkey', 'pk_evaluacion'),
        ('evaluacion', 'fk_evaluacion_hito', 'fk_evaluacion_hito'),
        ('evaluacion', 'fk_evaluacion_ruta', 'fk_evaluacion_ruta'),
        ('evaluacion', 'fk_evaluacion_visitante', 'fk_evaluacion_visitante'),
        ('evaluacion', 'evaluacion_calificacion_check', 'dom_evaluacion__calificacion'),
        ('evaluacion', 'evaluacion_indice_check', 'dom_evaluacion__indiceseguridad'),
        ('evaluacion', 'evaluacion_fk_ruta_completa', 'exp_evaluacion_r_1'),
        ('evaluacion', 'evaluacion_fk_hito_completa', 'exp_evaluacion_r_2'),
        ('evaluacion', 'evaluacion_ruta_o_hito', 'exp_evaluacion_r_3')
        ) AS v(tabla, viejo, nuevo)
    LOOP
        IF r.viejo <> r.nuevo AND EXISTS (
               SELECT 1 FROM pg_constraint
               WHERE conrelid = r.tabla::regclass AND conname = r.viejo) THEN
            EXECUTE format('ALTER TABLE %I RENAME CONSTRAINT %I TO %I', r.tabla, r.viejo, r.nuevo);
            v_hechos := v_hechos + 1;
        END IF;
    END LOOP;
    RAISE NOTICE '8A.3: % restricción(es) del módulo A renombrada(s) al estándar.', v_hechos;
END $$;


-- =============================================================================
-- VERIFICACIÓN · debe mostrar 8 · 1 · 0
-- =============================================================================
SELECT
    (SELECT count(*) FROM pg_indexes
      WHERE schemaname = 'public' AND indexname IN (
        'idx_clasifica_hito_categoria','idx_se_celebra_en_hito','idx_recorrido_en_curso',
        'idx_recorrido_ruta','idx_visita_hito','idx_evaluacion_ruta',
        'idx_evaluacion_hito','idx_evaluacion_visitante'))               AS indices_modulo_a,
    (SELECT count(*) FROM pg_proc
      WHERE prokind = 'p' AND proname = 'sp_cerrar_recorridos_inactivos')  AS procedimientos,
    (SELECT count(*) FROM pg_constraint k
      WHERE k.conrelid::regclass::text IN ('estado','municipio','parroquia','hito',
            'hito_horario_visita','categoria','clasifica_hito','evento','se_celebra_en',
            'anclaje_ra','recorrido','visita','evaluacion')
        AND k.contype IN ('p','u','f','c')
        AND k.conname !~ '^(pk|ak|fk|dom|exp)_')                         AS sin_nomenclatura;
