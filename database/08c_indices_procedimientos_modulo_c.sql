-- =============================================================================
-- RutasVenezuela · Grupo 5 · NRC 17392
-- 08c · DISEÑO FÍSICO Y PL/SQL AVANZADO DEL MÓDULO C
-- Autoría: Nadibeth Buiz (todo el archivo)
--
-- Qué agrega, siguiendo el material de la Prof. Marlene Goncalves:
--   8C.1  Índices secundarios del módulo C (tema «Índices» y Práctica 1–6).
--   8C.2  Procedimientos almacenados con CURSOR EXPLÍCITO
--         (DECLARE · OPEN · FETCH · EXIT WHEN · CLOSE), %TYPE, %ROWTYPE,
--         FOR UPDATE / WHERE CURRENT OF y EXCEPTION (temas «PL/SQL I y II»).
--   8C.3  El job diario (pg_cron) llama al procedimiento con CALL, como el
--         «Job → SP_PROCESAR_CANCELACION» del caso GETUR.
--   8C.4  Consulta de DIVISIÓN relacional («los guías que hablan TODOS los
--         idiomas pedidos»), estilo de los Ejercicios SQL.
--   8C.5  Nombres nemónicos de las restricciones del módulo C con el estándar
--         del tema «DDL»: PK_, AK_, FK_<tabla>_<referida>, DOM_<tabla>__<columna>,
--         EXP_<tabla>_R_<n>.
--
-- Cuándo correrlo: DESPUÉS del 07 (seguridad). Se puede correr más de una vez
-- sin romper nada (IF NOT EXISTS, CREATE OR REPLACE y renombres condicionados).
-- No borra ni modifica datos.
-- =============================================================================


-- =============================================================================
-- 8C.1 ÍNDICES SECUNDARIOS DEL MÓDULO C
-- -----------------------------------------------------------------------------
-- PostgreSQL crea solo un índice para cada PRIMARY KEY y cada UNIQUE, pero NO
-- para las claves foráneas. Sin índice, cada vez que se busca «las credenciales
-- de este visitante» o se borra/actualiza un registro referido (ON DELETE
-- RESTRICT / ON UPDATE CASCADE), el motor recorre la tabla completa (Table Scan).
-- Todos son B+-tree (la estructura dinámica y balanceada estándar), densos y
-- secundarios: no cambian el orden físico de la tabla.
-- =============================================================================

-- (1) Índice COMPUESTO + BASADO EN FUNCIÓN para la pantalla del validador
--     (M-08, v_credenciales_del_dia): «las credenciales del validador X para HOY».
--     Orden de columnas (Práctica 4): primero la de igualdad (validador), luego
--     la fecha. Así sirve también como índice de la FK fk_credencial_usuario.
--     La vista compara FechaHoraProgramada::date; un índice sobre la columna
--     cruda NO se usaría (Práctica 3), por eso se indexa la expresión.
CREATE INDEX IF NOT EXISTS idx_credencial_validador_dia
    ON credencial (IdUsuarioValidador, (FechaHoraProgramada::date));

-- (2) FK al visitante: «Mis credenciales» y la política RLS pol_cred_visitante.
CREATE INDEX IF NOT EXISTS idx_credencial_visitante
    ON credencial (TipoDocumento, NumeroDocumento);

-- (3) FK al servicio: credenciales de un servicio y el ON DELETE RESTRICT.
CREATE INDEX IF NOT EXISTS idx_credencial_servicio
    ON credencial (CodigoServicio);

-- (4) FK al hito: la usa sp_cancelar_credenciales_hito y el ON UPDATE CASCADE.
CREATE INDEX IF NOT EXISTS idx_credencial_hito
    ON credencial (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito);

-- (5) Índice PARCIAL para el estatus.
--     El tema de índices propone mapas de bits para columnas de pocos valores
--     (Estatus tiene solo 4). PostgreSQL no tiene índices bitmap persistentes;
--     su alternativa es el índice parcial: solo guarda las filas «emitido»,
--     que son las únicas que el job de vencimiento necesita leer. Es pequeño y
--     se mantiene barato aunque la tabla crezca con miles de canjes.
CREATE INDEX IF NOT EXISTS idx_credencial_emitidas
    ON credencial (FechaHoraProgramada)
    WHERE Estatus = 'emitido';

-- (6) Experiencias vigentes de una ruta (CON-07 b, VA-C-03):
--     WHERE ruta = … AND fecha BETWEEN FechaActivacion AND FechaVencimiento.
--     Las 3 columnas de igualdad van primero y la de rango al final. También
--     cubre la FK fk_experiencia_ruta (columnas iniciales).
CREATE INDEX IF NOT EXISTS idx_experiencia_ruta_vigencia
    ON experiencia (EstadoRuta, MunicipioRuta, NombreRuta, FechaVencimiento);

-- (7) y (8) FK de la experiencia a su comercio y a su guía (panel del oferente).
CREATE INDEX IF NOT EXISTS idx_experiencia_comercio
    ON experiencia (RIFComercio);
CREATE INDEX IF NOT EXISTS idx_experiencia_guia
    ON experiencia (NumeroRTN, CodigoLicencia);

-- (9) Índice BASADO EN FUNCIÓN (Práctica 3): VA-C-02 y VA-C-03 buscan
--     lower(Idioma) = lower('Italiano'). La PK (NumeroRTN, CodigoLicencia, Idioma)
--     no sirve para buscar por idioma (no es la columna inicial) ni para lower().
CREATE INDEX IF NOT EXISTS idx_guia_idioma_lower
    ON guia_idioma (lower(Idioma));

-- (10) FK de la zona del guía: VA-C-02 filtra guías por municipio asignado.
CREATE INDEX IF NOT EXISTS idx_guia_zona
    ON guia (EstadoZona, MunicipioZona);

-- (11) FK de la ruta en adscrito_a: VA-C-02 «guías adscritos a esta ruta».
--      La PK empieza por el guía, así que no sirve para buscar por ruta.
CREATE INDEX IF NOT EXISTS idx_adscrito_ruta
    ON adscrito_a (EstadoRuta, MunicipioRuta, NombreRuta);

-- (12) FK del funcionario a su institución (C.5 y la bandeja VA-C-05).
CREATE INDEX IF NOT EXISTS idx_funcionario_institucion
    ON funcionario (RIFInstitucion);

-- (13) FK del enlace institucional (institución → funcionario).
CREATE INDEX IF NOT EXISTS idx_institucion_enlace
    ON institucion (CedulaEnlace, RIFInstitucion);

-- (14) y (15) FK de los contenidos de la experiencia hacia hito y servicio.
CREATE INDEX IF NOT EXISTS idx_incluye_hito_hito
    ON incluye_hito (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito);
CREATE INDEX IF NOT EXISTS idx_incluye_servicio_servicio
    ON incluye_servicio (CodigoServicio);

-- Nota: la FK servicio.IdUsuarioOferente NO necesita índice nuevo: la cubre el
-- UNIQUE (IdUsuarioOferente, NombreServicio), porque es su columna inicial.
-- Equilibrio (Práctica 6): no se indexan columnas que no se consultan, porque
-- cada índice extra encarece INSERT/UPDATE/DELETE.


-- =============================================================================
-- 8C.2 PROCEDIMIENTOS ALMACENADOS CON CURSOR EXPLÍCITO
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 8C.2.1 sp_vencer_credenciales · VA-C-04 (vencimiento automático)
-- Recorre una por una las credenciales «emitidas» cuya fecha ya pasó, las pasa
-- a «vencido» y le avisa al visitante con una notificación «credencial_vencida».
--   · Cursor explícito con parámetro y FOR UPDATE: bloquea cada fila leída para
--     que nadie la canjee mientras se vence.
--   · UPDATE … WHERE CURRENT OF: actualiza exactamente la fila del cursor.
--   · %ROWTYPE para la fila completa y %TYPE para el usuario del visitante.
--   · Si algo falla, EXCEPTION deshace TODO el lote (o vencen todas o ninguna).
-- Uso: CALL sp_vencer_credenciales();              -- con la fecha de hoy
--      CALL sp_vencer_credenciales(DATE '2026-12-09');
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_vencer_credenciales(
    IN    p_hoy   DATE    DEFAULT CURRENT_DATE,
    INOUT p_total INTEGER DEFAULT 0
)
LANGUAGE plpgsql AS $$
DECLARE
    -- Credenciales pendientes cuya fecha programada es anterior a p_corte.
    -- La condición «FechaHoraProgramada < p_corte» usa el índice parcial
    -- idx_credencial_emitidas (no se aplica ninguna función sobre la columna).
    c_pendientes CURSOR (p_corte DATE) FOR
        SELECT *
        FROM credencial
        WHERE Estatus = 'emitido'
          AND FechaHoraProgramada < p_corte
        ORDER BY FechaHoraProgramada
        FOR UPDATE;
    r_credencial credencial%ROWTYPE;
    v_idusuario  visitante.IdUsuario%TYPE;
BEGIN
    p_total := 0;
    BEGIN
        OPEN c_pendientes(p_hoy);
        LOOP
            FETCH c_pendientes INTO r_credencial;
            EXIT WHEN NOT FOUND;

            UPDATE credencial
            SET Estatus = 'vencido'
            WHERE CURRENT OF c_pendientes;

            SELECT IdUsuario INTO v_idusuario
            FROM visitante
            WHERE TipoDocumento   = r_credencial.TipoDocumento
              AND NumeroDocumento = r_credencial.NumeroDocumento;

            INSERT INTO notificacion (Titulo, Mensaje, TipoNotificacion, IdUsuario)
            VALUES ('Credencial vencida ' || r_credencial.CodigoCredencial,
                    'Tu credencial programada para el '
                        || to_char(r_credencial.FechaHoraProgramada, 'DD/MM/YYYY')
                        || ' venció sin canjearse.',
                    'credencial_vencida',
                    v_idusuario);

            p_total := p_total + 1;
        END LOOP;
        CLOSE c_pendientes;
    EXCEPTION
        WHEN OTHERS THEN
            RAISE EXCEPTION 'VA-C-04: no se venció ninguna credencial (se deshizo el lote). Causa: %',
                SQLERRM;
    END;
    RAISE NOTICE 'VA-C-04: % credencial(es) vencida(s) y notificada(s).', p_total;
END;
$$;
COMMENT ON PROCEDURE sp_vencer_credenciales(DATE, INTEGER) IS
    'VA-C-04 · Cursor explícito FOR UPDATE + WHERE CURRENT OF · Autoría: Nadibeth Buiz';

-- La función de siempre queda como una envoltura del procedimiento: la lógica
-- vive en un solo lugar y lo que ya la usaba (06c C.23, permisos del 07) sigue
-- funcionando igual.
CREATE OR REPLACE FUNCTION fn_vencer_credenciales(p_hoy DATE DEFAULT CURRENT_DATE)
RETURNS INTEGER LANGUAGE plpgsql AS $$
DECLARE
    v_total INTEGER := 0;
BEGIN
    CALL sp_vencer_credenciales(p_hoy, v_total);
    RETURN v_total;
END;
$$;
COMMENT ON FUNCTION fn_vencer_credenciales(DATE) IS
    'VA-C-04 · Envoltura de sp_vencer_credenciales · Autoría: Nadibeth Buiz';


-- -----------------------------------------------------------------------------
-- 8C.2.2 sp_cancelar_credenciales_hito · REQ-C-08 (baja de credenciales)
-- Cuando un hito deja de estar «disponible» (en restauración, clausurado o
-- cerrado), cancela las credenciales «emitidas» para ese hito en el rango de
-- fechas indicado y avisa a cada visitante (notificación «hito_cerrado»).
-- Complementa VA-A-01 de Stephany, que avisa a quienes recorren la ruta.
--
-- Seguridad (tema PL/SQL II: «se otorgan permisos al procedimiento, no a las
-- tablas»): la institución y el funcionario NO tienen UPDATE sobre credencial;
-- solo reciben EXECUTE sobre este procedimiento, que corre con los derechos de
-- su dueño (SECURITY DEFINER) y aplica sus propias validaciones. La bitácora
-- de Aaron registra igualmente quién lo ejecutó (usa app.id_usuario).
--
-- Uso: CALL sp_cancelar_credenciales_hito('Falcón','Colina','La Vela de Coro',
--          'Iglesia de Nuestra Señora del Carmen de La Vela',
--          DATE '2026-12-10', DATE '2026-12-20');
--      Si p_hasta se omite, cancela todas las futuras desde p_desde.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_cancelar_credenciales_hito(
    IN    p_estado     VARCHAR,
    IN    p_municipio  VARCHAR,
    IN    p_parroquia  VARCHAR,
    IN    p_hito       VARCHAR,
    IN    p_desde      DATE    DEFAULT CURRENT_DATE,
    IN    p_hasta      DATE    DEFAULT NULL,
    INOUT p_canceladas INTEGER DEFAULT 0
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    c_afectadas CURSOR (p_ini DATE, p_fin DATE) FOR
        SELECT c.CodigoCredencial, c.FechaHoraProgramada, c.MontoAbonado, v.IdUsuario
        FROM credencial c
        JOIN visitante v ON v.TipoDocumento   = c.TipoDocumento
                        AND v.NumeroDocumento = c.NumeroDocumento
        WHERE c.EstadoHito    = p_estado
          AND c.MunicipioHito = p_municipio
          AND c.ParroquiaHito = p_parroquia
          AND c.NombreHito    = p_hito
          AND c.Estatus       = 'emitido'
          AND c.FechaHoraProgramada::date BETWEEN p_ini AND p_fin
        ORDER BY c.FechaHoraProgramada
        FOR UPDATE OF c;
    r_hito       hito%ROWTYPE;
    v_hasta      DATE;
    v_codigo     credencial.CodigoCredencial%TYPE;
    v_fecha      credencial.FechaHoraProgramada%TYPE;
    v_monto      credencial.MontoAbonado%TYPE;
    v_idusuario  visitante.IdUsuario%TYPE;
BEGIN
    p_canceladas := 0;

    -- 1 · Validaciones (si fallan, no se toca nada)
    SELECT * INTO r_hito
    FROM hito
    WHERE NombreEstado = p_estado AND NombreMunicipio = p_municipio
      AND NombreParroquia = p_parroquia AND NombreHito = p_hito;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'REQ-C-08: el hito «%» no existe en %, %, %.',
            p_hito, p_estado, p_municipio, p_parroquia;
    END IF;
    IF r_hito.EstadoOperativo = 'disponible' THEN
        RAISE EXCEPTION 'REQ-C-08: «%» está disponible; solo se cancelan credenciales de hitos cerrados o en restauración.',
            p_hito;
    END IF;
    IF p_hasta IS NOT NULL AND p_hasta < p_desde THEN
        RAISE EXCEPTION 'REQ-C-08: la fecha final (%) es anterior a la inicial (%).', p_hasta, p_desde;
    END IF;

    -- Cerrado permanentemente: se cancelan todas las futuras, sin tope.
    IF r_hito.EstadoOperativo = 'cerrado permanentemente' OR p_hasta IS NULL THEN
        v_hasta := DATE 'infinity';
    ELSE
        v_hasta := p_hasta;
    END IF;

    -- 2 · Recorrido con cursor explícito (todo o nada)
    BEGIN
        OPEN c_afectadas(p_desde, v_hasta);
        LOOP
            FETCH c_afectadas INTO v_codigo, v_fecha, v_monto, v_idusuario;
            EXIT WHEN NOT FOUND;

            UPDATE credencial
            SET Estatus = 'cancelado'
            WHERE CURRENT OF c_afectadas;

            INSERT INTO notificacion (Titulo, Mensaje, TipoNotificacion, IdUsuario)
            VALUES ('Credencial cancelada ' || v_codigo,
                    'Tu credencial ' || v_codigo || ' para el ' || to_char(v_fecha, 'DD/MM/YYYY')
                        || ' en «' || p_hito || '» fue cancelada porque el hito está «'
                        || r_hito.EstadoOperativo || '». Monto abonado: Bs. '
                        || to_char(v_monto, 'FM999999990.00') || '.',
                    'hito_cerrado',
                    v_idusuario);

            p_canceladas := p_canceladas + 1;
        END LOOP;
        CLOSE c_afectadas;
    EXCEPTION
        WHEN OTHERS THEN
            RAISE EXCEPTION 'REQ-C-08: no se canceló ninguna credencial (se deshizo el lote). Causa: %',
                SQLERRM;
    END;
    RAISE NOTICE 'REQ-C-08: % credencial(es) de «%» cancelada(s) y notificada(s).', p_canceladas, p_hito;
END;
$$;
COMMENT ON PROCEDURE sp_cancelar_credenciales_hito(VARCHAR, VARCHAR, VARCHAR, VARCHAR, DATE, DATE, INTEGER) IS
    'REQ-C-08 · Cursor explícito con parámetros + SECURITY DEFINER · Autoría: Nadibeth Buiz';

-- Privilegios sobre los procedimientos (DCL): nadie por defecto, y EXECUTE solo
-- a quien corresponde. El vencimiento lo corre el job (dueño de la base).
REVOKE ALL ON PROCEDURE sp_vencer_credenciales(DATE, INTEGER) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_cancelar_credenciales_hito(VARCHAR, VARCHAR, VARCHAR, VARCHAR, DATE, DATE, INTEGER) FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_institucion') THEN
        GRANT EXECUTE ON PROCEDURE sp_cancelar_credenciales_hito(VARCHAR, VARCHAR, VARCHAR, VARCHAR, DATE, DATE, INTEGER)
            TO rol_institucion, rol_funcionario, rol_admin;
    END IF;
END $$;


-- =============================================================================
-- 8C.3 JOB DIARIO: pg_cron llama al procedimiento (VA-C-04)
-- Igual que el flujo «No-Show» de GETUR: un job externo detecta y llama al SP.
-- Si pg_cron no está activo, avisa y sigue (se puede llamar a mano con CALL).
-- =============================================================================
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
        PERFORM cron.unschedule(jobid) FROM cron.job WHERE jobname = 'rutas_vencer_credenciales';
        PERFORM cron.schedule('rutas_vencer_credenciales', '5 4 * * *',
                              'CALL public.sp_vencer_credenciales()');
        RAISE NOTICE 'Job rutas_vencer_credenciales: cada día a las 04:05 UTC (00:05 Caracas) ejecuta CALL sp_vencer_credenciales().';
    ELSE
        RAISE NOTICE 'pg_cron no está activo: el vencimiento se puede ejecutar a mano con CALL sp_vencer_credenciales();';
    END IF;
END $$;


-- =============================================================================
-- 8C.4 DIVISIÓN RELACIONAL · Guías que hablan TODOS los idiomas pedidos
-- Complementa VA-C-02: un grupo con varios idiomas necesita un guía que los
-- domine todos. «Todos» se escribe con doble NOT EXISTS (como en los
-- Ejercicios SQL): no existe un idioma pedido que el guía no hable.
-- Usa el índice basado en función idx_guia_idioma_lower.
-- Uso: SELECT * FROM fn_vac02_guias_con_todos_los_idiomas(ARRAY['español','inglés']);
--      (opcional) filtrar por municipio de la zona asignada.
-- =============================================================================
CREATE OR REPLACE FUNCTION fn_vac02_guias_con_todos_los_idiomas(
    p_idiomas   TEXT[],
    p_estado    TEXT DEFAULT NULL,
    p_municipio TEXT DEFAULT NULL)
RETURNS TABLE (Guia TEXT, NumeroRTN TEXT, CodigoLicencia TEXT, Idiomas TEXT,
               EstadoZona TEXT, MunicipioZona TEXT, AniosTrayectoria INTEGER, TarifaHoraria NUMERIC)
LANGUAGE sql STABLE AS $$
    SELECT g.Nombres || ' ' || g.Apellidos, g.NumeroRTN::TEXT, g.CodigoLicencia::TEXT,
           (SELECT string_agg(i.Idioma, ', ' ORDER BY i.Idioma) FROM guia_idioma i
            WHERE i.NumeroRTN = g.NumeroRTN AND i.CodigoLicencia = g.CodigoLicencia),
           g.EstadoZona::TEXT, g.MunicipioZona::TEXT, g.AniosTrayectoria, g.TarifaHoraria
    FROM guia g
    WHERE (p_estado IS NULL OR g.EstadoZona = p_estado)
      AND (p_municipio IS NULL OR g.MunicipioZona = p_municipio)
      AND NOT EXISTS (                                  -- no hay idioma pedido…
            SELECT 1 FROM unnest(p_idiomas) AS pedido(idioma)
            WHERE NOT EXISTS (                          -- …que el guía no hable
                  SELECT 1 FROM guia_idioma gi
                  WHERE gi.NumeroRTN = g.NumeroRTN
                    AND gi.CodigoLicencia = g.CodigoLicencia
                    AND lower(gi.Idioma) = lower(pedido.idioma)))
    ORDER BY g.AniosTrayectoria DESC, g.TarifaHoraria;
$$;
COMMENT ON FUNCTION fn_vac02_guias_con_todos_los_idiomas(TEXT[], TEXT, TEXT) IS
    'VA-C-02 · División relacional (doble NOT EXISTS) · Autoría: Nadibeth Buiz';
REVOKE ALL ON FUNCTION fn_vac02_guias_con_todos_los_idiomas(TEXT[], TEXT, TEXT) FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_visitante') THEN
        GRANT EXECUTE ON FUNCTION fn_vac02_guias_con_todos_los_idiomas(TEXT[], TEXT, TEXT)
            TO rol_visitante, rol_guia, rol_comercio, rol_institucion, rol_funcionario, rol_admin;
    END IF;
END $$;


-- =============================================================================
-- 8C.5 NOMBRES NEMÓNICOS DE LAS RESTRICCIONES DEL MÓDULO C (tema «DDL»)
-- Estándar de la profesora:
--   PK_<tabla> · AK_<tabla>[_<columnas>] · FK_<tabla>_<tabla referida>
--   DOM_<tabla>__<columna> (CHECK de una columna) · EXP_<tabla>_R_<n> (CHECK de tabla)
-- En PostgreSQL los nombres sin comillas quedan en minúsculas.
-- Solo renombra si el nombre viejo existe (se puede correr más de una vez).
-- Ningún trigger, vista, backend ni frontend depende de estos nombres.
-- =============================================================================
DO $$
DECLARE
    r RECORD;
    v_hechos INTEGER := 0;
BEGIN
    FOR r IN
        SELECT * FROM (VALUES
        ('adscrito_a', 'adscrito_a_pkey', 'pk_adscrito_a'),
        ('adscrito_a', 'fk_adscrito_guia', 'fk_adscrito_a_guia'),
        ('adscrito_a', 'fk_adscrito_ruta', 'fk_adscrito_a_ruta'),
        ('comercio', 'comercio_idusuario_key', 'ak_comercio_idusuario'),
        ('comercio', 'comercio_razonsocial_key', 'ak_comercio_razonsocial'),
        ('comercio', 'comercio_pkey', 'pk_comercio'),
        ('comercio', 'fk_comercio_usuario', 'fk_comercio_usuario'),
        ('comercio', 'comercio_aforo_check', 'dom_comercio__aforo'),
        ('comercio', 'comercio_cuenta_check', 'dom_comercio__cuentabancaria'),
        ('comercio', 'comercio_horario_check', 'exp_comercio_r_1'),
        ('comercio', 'comercio_rif_check', 'dom_comercio__rifcomercio'),
        ('credencial', 'credencial_pkey', 'pk_credencial'),
        ('credencial', 'fk_credencial_hito', 'fk_credencial_hito'),
        ('credencial', 'fk_credencial_servicio', 'fk_credencial_servicio'),
        ('credencial', 'fk_credencial_validador', 'fk_credencial_usuario'),
        ('credencial', 'fk_credencial_visitante', 'fk_credencial_visitante'),
        ('credencial', 'credencial_beneficiarios_check', 'dom_credencial__cantidadbeneficiarios'),
        ('credencial', 'credencial_canje_check', 'exp_credencial_r_1'),
        ('credencial', 'credencial_canje_mismo_dia_check', 'exp_credencial_r_2'),
        ('credencial', 'credencial_estatus_check', 'dom_credencial__estatus'),
        ('credencial', 'credencial_fk_hito_completa', 'exp_credencial_r_3'),
        ('credencial', 'credencial_hito_o_servicio', 'exp_credencial_r_4'),
        ('credencial', 'credencial_monto_check', 'dom_credencial__montoabonado'),
        ('experiencia', 'experiencia_codigopromocional_key', 'ak_experiencia'),
        ('experiencia', 'experiencia_pkey', 'pk_experiencia'),
        ('experiencia', 'fk_experiencia_comercio', 'fk_experiencia_comercio'),
        ('experiencia', 'fk_experiencia_guia', 'fk_experiencia_guia'),
        ('experiencia', 'fk_experiencia_ruta', 'fk_experiencia_ruta'),
        ('experiencia', 'experiencia_cupo_check', 'dom_experiencia__cupomaximo'),
        ('experiencia', 'experiencia_descuento_check', 'dom_experiencia__porcentajedescuento'),
        ('experiencia', 'experiencia_precio_check', 'dom_experiencia__preciototal'),
        ('experiencia', 'experiencia_vigencia_check', 'exp_experiencia_r_1'),
        ('funcionario', 'funcionario_cedula_institucion_key', 'ak_funcionario_cedulafuncionario_rifinstitucion'),
        ('funcionario', 'funcionario_correoinstitucional_key', 'ak_funcionario_correoinstitucional'),
        ('funcionario', 'funcionario_idusuario_key', 'ak_funcionario_idusuario'),
        ('funcionario', 'funcionario_pkey', 'pk_funcionario'),
        ('funcionario', 'fk_funcionario_institucion', 'fk_funcionario_institucion'),
        ('funcionario', 'fk_funcionario_usuario', 'fk_funcionario_usuario'),
        ('funcionario', 'funcionario_cedula_check', 'dom_funcionario__cedulafuncionario'),
        ('funcionario', 'funcionario_correo_check', 'dom_funcionario__correoinstitucional'),
        ('guia', 'guia_idusuario_key', 'ak_guia'),
        ('guia', 'guia_pkey', 'pk_guia'),
        ('guia', 'fk_guia_municipio', 'fk_guia_municipio'),
        ('guia', 'fk_guia_usuario', 'fk_guia_usuario'),
        ('guia', 'guia_aniostrayectoria_check', 'dom_guia__aniostrayectoria'),
        ('guia', 'guia_tarifahoraria_check', 'dom_guia__tarifahoraria'),
        ('guia_especialidad', 'guia_especialidad_pkey', 'pk_guia_especialidad'),
        ('guia_especialidad', 'fk_especialidad_guia', 'fk_guia_especialidad_guia'),
        ('guia_idioma', 'guia_idioma_pkey', 'pk_guia_idioma'),
        ('guia_idioma', 'fk_idioma_guia', 'fk_guia_idioma_guia'),
        ('incluye_hito', 'incluye_hito_pkey', 'pk_incluye_hito'),
        ('incluye_hito', 'fk_incluyehito_experiencia', 'fk_incluye_hito_experiencia'),
        ('incluye_hito', 'fk_incluyehito_hito', 'fk_incluye_hito_hito'),
        ('incluye_servicio', 'incluye_servicio_pkey', 'pk_incluye_servicio'),
        ('incluye_servicio', 'fk_incluyeservicio_experiencia', 'fk_incluye_servicio_experiencia'),
        ('incluye_servicio', 'fk_incluyeservicio_servicio', 'fk_incluye_servicio_servicio'),
        ('institucion', 'institucion_cedulaenlace_key', 'ak_institucion_cedulaenlace'),
        ('institucion', 'institucion_denominacion_key', 'ak_institucion_denominacionoficial'),
        ('institucion', 'institucion_idusuario_key', 'ak_institucion_idusuario'),
        ('institucion', 'institucion_pkey', 'pk_institucion'),
        ('institucion', 'fk_institucion_enlace', 'fk_institucion_funcionario'),
        ('institucion', 'fk_institucion_usuario', 'fk_institucion_usuario'),
        ('institucion', 'institucion_nivelterritorial_check', 'dom_institucion__nivelterritorial'),
        ('institucion', 'institucion_rif_check', 'dom_institucion__rifinstitucion'),
        ('servicio', 'servicio_nombre_por_oferente_key', 'ak_servicio'),
        ('servicio', 'servicio_pkey', 'pk_servicio'),
        ('servicio', 'fk_servicio_oferente', 'fk_servicio_usuario'),
        ('servicio', 'servicio_elevacion_check', 'dom_servicio__elevacion'),
        ('servicio', 'servicio_latitud_check', 'dom_servicio__latitud'),
        ('servicio', 'servicio_longitud_check', 'dom_servicio__longitud'),
        ('servicio', 'servicio_precio_check', 'dom_servicio__precio'),
        ('usuario', 'usuario_pkey', 'pk_usuario'),
        ('usuario', 'usuario_contrasena_hash_check', 'dom_usuario__contrasena'),
        ('visitante', 'visitante_idusuario_key', 'ak_visitante'),
        ('visitante', 'visitante_pkey', 'pk_visitante'),
        ('visitante', 'fk_visitante_usuario', 'fk_visitante_usuario'),
        ('visitante', 'visitante_gruposanguineo_check', 'dom_visitante__gruposanguineo'),
        ('visitante', 'visitante_tipodocumento_check', 'dom_visitante__tipodocumento'),
        ('visitante_accesibilidad', 'visitante_accesibilidad_pkey', 'pk_visitante_accesibilidad'),
        ('visitante_accesibilidad', 'fk_accesibilidad_visitante', 'fk_visitante_accesibilidad_visitante')
        ) AS v(tabla, viejo, nuevo)
    LOOP
        IF r.viejo <> r.nuevo AND EXISTS (
               SELECT 1 FROM pg_constraint
               WHERE conrelid = r.tabla::regclass AND conname = r.viejo) THEN
            EXECUTE format('ALTER TABLE %I RENAME CONSTRAINT %I TO %I', r.tabla, r.viejo, r.nuevo);
            v_hechos := v_hechos + 1;
        END IF;
    END LOOP;
    RAISE NOTICE '8C.5: % restricción(es) del módulo C renombrada(s) al estándar de la profesora.', v_hechos;
END $$;


-- =============================================================================
-- 8C.6 FORMATO DE LA CÉDULA DEL VISITANTE (REQ-C-02)
-- El login acepta «27845613» y lo convierte en «V-27845613», pero el registro
-- guardaba la cédula tal como se escribía. Quien se registraba sin «V-» luego no
-- podía entrar («algún dato es incorrecto»). Se corrige en los dos lados:
--   1 · Se normalizan las cédulas ya guardadas (27845613 → V-27845613).
--       Las FK con ON UPDATE CASCADE actualizan credenciales, visitas, etc.
--   2 · Restricción explícita (usa dos columnas: EXP_) para que no vuelva a pasar.
-- =============================================================================
UPDATE visitante
SET NumeroDocumento = CASE
        WHEN upper(replace(trim(NumeroDocumento), '.', '')) ~ '^[0-9]{6,9}$'
            THEN 'V-' || upper(replace(trim(NumeroDocumento), '.', ''))
        ELSE regexp_replace(upper(replace(trim(NumeroDocumento), '.', '')), '^([VE])-?([0-9]{6,9})$', '\1-\2')
    END
WHERE TipoDocumento = 'cédula'
  AND NumeroDocumento !~ '^[VE]-[0-9]{6,9}$';

-- El UPDATE deja pendiente el trigger diferido RR-C-01 (se revisa al final de la
-- transacción) y PostgreSQL no permite ALTER TABLE con eventos pendientes.
-- SET CONSTRAINTS … IMMEDIATE lo revisa ahora mismo y libera la tabla.
SET CONSTRAINTS ALL IMMEDIATE;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint
                   WHERE conrelid = 'visitante'::regclass AND conname = 'exp_visitante_r_1') THEN
        ALTER TABLE visitante ADD CONSTRAINT exp_visitante_r_1
            CHECK (TipoDocumento <> 'cédula' OR NumeroDocumento ~ '^[VE]-[0-9]{6,9}$');
    END IF;
END $$;


-- =============================================================================
-- VERIFICACIÓN · debe mostrar 15 · 2 · 1 · 0
-- =============================================================================
SELECT
    (SELECT count(*) FROM pg_indexes
      WHERE schemaname = 'public' AND indexname IN (
        'idx_credencial_validador_dia','idx_credencial_visitante','idx_credencial_servicio',
        'idx_credencial_hito','idx_credencial_emitidas','idx_experiencia_ruta_vigencia',
        'idx_experiencia_comercio','idx_experiencia_guia','idx_guia_idioma_lower','idx_guia_zona',
        'idx_adscrito_ruta','idx_funcionario_institucion','idx_institucion_enlace',
        'idx_incluye_hito_hito','idx_incluye_servicio_servicio'))         AS indices_modulo_c,
    (SELECT count(*) FROM pg_proc
      WHERE prokind = 'p' AND proname IN ('sp_vencer_credenciales','sp_cancelar_credenciales_hito'))
                                                                         AS procedimientos,
    (SELECT count(*) FROM pg_proc
      WHERE proname = 'fn_vac02_guias_con_todos_los_idiomas')            AS division,
    (SELECT count(*) FROM pg_constraint k
      WHERE k.conrelid::regclass::text IN ('usuario','visitante','visitante_accesibilidad','guia',
            'guia_idioma','guia_especialidad','adscrito_a','comercio','institucion','funcionario',
            'servicio','experiencia','incluye_hito','incluye_servicio','credencial')
        AND k.contype IN ('p','u','f','c')
        AND k.conname !~ '^(pk|ak|fk|dom|exp)_')                         AS sin_nomenclatura;


-- =============================================================================
-- PARA LA DEFENSA (no se ejecuta solo: copiar y correr a mano)
-- -----------------------------------------------------------------------------
-- a) Ver que el motor usa los índices. Con pocos datos PostgreSQL prefiere leer
--    la tabla completa (es más barato); para la demostración se apaga ese camino:
--      SET enable_seqscan = off;
--      EXPLAIN SELECT * FROM v_credenciales_del_dia WHERE IdUsuarioValidador = 12;
--      EXPLAIN SELECT * FROM guia_idioma WHERE lower(Idioma) = 'italiano';
--      EXPLAIN SELECT * FROM credencial WHERE Estatus = 'emitido'
--                AND FechaHoraProgramada < CURRENT_DATE;
--      RESET enable_seqscan;
-- b) Procedimientos:
--      CALL sp_vencer_credenciales();
--      SELECT * FROM fn_vac02_guias_con_todos_los_idiomas(ARRAY['español','inglés']);
-- =============================================================================