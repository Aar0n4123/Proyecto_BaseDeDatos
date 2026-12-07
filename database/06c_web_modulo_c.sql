-- ============================================================================
-- RutasVenezuela · 06c_web_modulo_c.sql
-- Funciones y vistas que usan las pantallas web del módulo C (M-02 a M-08, M-18, M-19)
-- y la programación diaria del vencimiento de credenciales (VA-C-04)
-- Autoría: Nadibeth Buiz · Grupo 5 · UCAB · NRC 17392
-- Requisito: haber ejecutado 01 a 06b. Se puede volver a ejecutar sin problema.
-- Seguridad (Aaron, 07_seguridad.sql): dar EXECUTE/SELECT al rol de la aplicación sobre
--   fn_registrar_guia, fn_registrar_comercio, fn_registrar_institucion, fn_registrar_funcionario,
--   fn_emitir_credencial, fn_con07_experiencias_de_credencial, v_hito_con_entrada,
--   v_rep_c04_necesidades y v_rep_c05_canjes_por_hora.
-- ============================================================================


-- C.15 · Registro de un guía con su cuenta, idiomas y especialidades (REQ-C-01, REQ-C-03)
-- RR-C-11 (al menos un idioma y una especialidad) lo verifica su trigger al confirmar.
CREATE OR REPLACE FUNCTION fn_registrar_guia(
    p_rtn TEXT, p_licencia TEXT, p_nombres TEXT, p_apellidos TEXT, p_acreditacion TEXT,
    p_anios INTEGER, p_tarifa NUMERIC, p_estado TEXT, p_municipio TEXT,
    p_idiomas TEXT[], p_especialidades TEXT[], p_clave TEXT)
RETURNS INTEGER LANGUAGE plpgsql AS $$
DECLARE v_id INTEGER;
BEGIN
    v_id := fn_crear_usuario(p_clave);
    INSERT INTO guia (NumeroRTN, CodigoLicencia, Nombres, Apellidos, Acreditacion, AniosTrayectoria,
                      TarifaHoraria, EstadoZona, MunicipioZona, IdUsuario)
    VALUES (p_rtn, p_licencia, p_nombres, p_apellidos, p_acreditacion, p_anios, p_tarifa,
            p_estado, p_municipio, v_id);
    INSERT INTO guia_idioma (NumeroRTN, CodigoLicencia, Idioma)
        SELECT DISTINCT p_rtn, p_licencia, trim(x) FROM unnest(p_idiomas) x WHERE trim(x) <> '';
    INSERT INTO guia_especialidad (NumeroRTN, CodigoLicencia, Especialidad)
        SELECT DISTINCT p_rtn, p_licencia, trim(x) FROM unnest(p_especialidades) x WHERE trim(x) <> '';
    RETURN v_id;
END;
$$;
COMMENT ON FUNCTION fn_registrar_guia(TEXT,TEXT,TEXT,TEXT,TEXT,INTEGER,NUMERIC,TEXT,TEXT,TEXT[],TEXT[],TEXT)
    IS 'Registro de guía con su cuenta (REQ-C-01, REQ-C-03) · Autoría: Nadibeth Buiz';

-- C.16 · Registro de un comercio con su cuenta (REQ-C-01, REQ-C-04)
CREATE OR REPLACE FUNCTION fn_registrar_comercio(
    p_rif TEXT, p_razon_social TEXT, p_categoria TEXT, p_aforo INTEGER, p_permiso TEXT,
    p_cuenta TEXT, p_abre TIME, p_cierra TIME, p_clave TEXT)
RETURNS INTEGER LANGUAGE plpgsql AS $$
DECLARE v_id INTEGER;
BEGIN
    v_id := fn_crear_usuario(p_clave);
    INSERT INTO comercio (RIFComercio, RazonSocial, CategoriaComercial, Aforo, NumeroPermisoSanitario,
                          CuentaBancaria, HoraApertura, HoraCierre, IdUsuario)
    VALUES (upper(p_rif), p_razon_social, p_categoria, p_aforo, p_permiso, p_cuenta, p_abre, p_cierra, v_id);
    RETURN v_id;
END;
$$;
COMMENT ON FUNCTION fn_registrar_comercio(TEXT,TEXT,TEXT,INTEGER,TEXT,TEXT,TIME,TIME,TEXT)
    IS 'Registro de comercio con su cuenta (REQ-C-01, REQ-C-04) · Autoría: Nadibeth Buiz';

-- C.17 · Registro de una institución junto con su funcionario enlace (REQ-C-01, REQ-C-05)
-- La institución exige un enlace (TIENE_ENLACE, RE-31) y el enlace exige su institución:
-- por eso la FK institución → funcionario es DEFERRABLE y ambas filas nacen en la misma transacción.
CREATE OR REPLACE FUNCTION fn_registrar_institucion(
    p_rif TEXT, p_denominacion TEXT, p_nivel TEXT, p_decreto TEXT, p_clave_institucion TEXT,
    p_cedula_enlace TEXT, p_nombres_enlace TEXT, p_apellidos_enlace TEXT, p_cargo_enlace TEXT,
    p_correo_enlace TEXT, p_clave_enlace TEXT)
RETURNS INTEGER LANGUAGE plpgsql AS $$
DECLARE v_id INTEGER; v_id_enlace INTEGER;
BEGIN
    v_id := fn_crear_usuario(p_clave_institucion);
    INSERT INTO institucion (RIFInstitucion, DenominacionOficial, NivelTerritorial, DecretoAdscripcion,
                             CedulaEnlace, IdUsuario)
    VALUES (upper(p_rif), p_denominacion, p_nivel, p_decreto, upper(p_cedula_enlace), v_id);
    v_id_enlace := fn_crear_usuario(p_clave_enlace);
    INSERT INTO funcionario (CedulaFuncionario, Nombres, Apellidos, Cargo, CorreoInstitucional,
                             RIFInstitucion, IdUsuario)
    VALUES (upper(p_cedula_enlace), p_nombres_enlace, p_apellidos_enlace, p_cargo_enlace,
            lower(p_correo_enlace), upper(p_rif), v_id_enlace);
    RETURN v_id;
END;
$$;
COMMENT ON FUNCTION fn_registrar_institucion(TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT)
    IS 'Registro de institución con su enlace (REQ-C-01, REQ-C-05, RE-31) · Autoría: Nadibeth Buiz';

-- C.18 · Alta de un funcionario por su institución (REQ-C-09 C)
CREATE OR REPLACE FUNCTION fn_registrar_funcionario(
    p_rif TEXT, p_cedula TEXT, p_nombres TEXT, p_apellidos TEXT, p_cargo TEXT, p_correo TEXT, p_clave TEXT)
RETURNS INTEGER LANGUAGE plpgsql AS $$
DECLARE v_id INTEGER;
BEGIN
    v_id := fn_crear_usuario(p_clave);
    INSERT INTO funcionario (CedulaFuncionario, Nombres, Apellidos, Cargo, CorreoInstitucional,
                             RIFInstitucion, IdUsuario)
    VALUES (upper(p_cedula), p_nombres, p_apellidos, p_cargo, lower(p_correo), upper(p_rif), v_id);
    RETURN v_id;
END;
$$;
COMMENT ON FUNCTION fn_registrar_funcionario(TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT)
    IS 'Alta de funcionario (REQ-C-09 C) · Autoría: Nadibeth Buiz';

-- C.19 · Hitos que exigen credencial, con su tarifa de referencia y su horario (M-07)
-- Un hito de libre acceso no necesita credencial. La tarifa de referencia por persona es
-- el promedio de lo abonado por beneficiario en ese hito (5 $ si aún no hay ventas).
CREATE OR REPLACE VIEW v_hito_con_entrada AS
SELECT h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito, h.EstadoOperativo,
       coalesce((SELECT round(avg(c.MontoAbonado / c.CantidadBeneficiarios), 2) FROM credencial c
                 WHERE (c.EstadoHito, c.MunicipioHito, c.ParroquiaHito, c.NombreHito)
                     = (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito)), 5.00) AS TarifaPorPersona,
       (SELECT string_agg(DISTINCT to_char(y.HoraApertura, 'HH24:MI') || '–' || to_char(y.HoraCierre, 'HH24:MI'), ' / ')
        FROM hito_horario_visita y
        WHERE (y.NombreEstado, y.NombreMunicipio, y.NombreParroquia, y.NombreHito)
            = (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito)) AS Horario,
       (SELECT json_agg(json_build_object('dia', y.DiaSemana, 'abre', to_char(y.HoraApertura, 'HH24:MI'),
                                          'cierra', to_char(y.HoraCierre, 'HH24:MI')))
        FROM hito_horario_visita y
        WHERE (y.NombreEstado, y.NombreMunicipio, y.NombreParroquia, y.NombreHito)
            = (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito))::TEXT AS HorarioDias
FROM hito h
WHERE NOT h.LibreAcceso AND h.EstadoOperativo = 'disponible';
COMMENT ON VIEW v_hito_con_entrada IS 'Hitos con entrada: tarifa de referencia y horario (M-07) · Autoría: Nadibeth Buiz';

-- C.20 · Emisión de una credencial (REQ-C-08 C, VA-C-01)
-- Recibe el hito (4 partes de su clave) o el servicio. Calcula el monto (tarifa × beneficiarios)
-- y asigna el validador según RR-C-02: el comercio o guía que ofrece el servicio, o el guía
-- de la zona del hito. Antes de insertar comprueba que la fecha sea futura y que caiga dentro
-- del horario de visita del hito o de atención del comercio (RE-19). Devuelve el código generado.
CREATE OR REPLACE FUNCTION fn_emitir_credencial(
    p_tipo_documento TEXT, p_numero_documento TEXT, p_fecha_hora TIMESTAMP, p_beneficiarios INTEGER,
    p_estado TEXT, p_municipio TEXT, p_parroquia TEXT, p_hito TEXT, p_codigo_servicio TEXT)
RETURNS TEXT LANGUAGE plpgsql AS $$
DECLARE
    v_monto NUMERIC; v_validador INTEGER; v_codigo TEXT; v_abre TIME; v_cierra TIME; v_tipo TEXT;
BEGIN
    IF p_fecha_hora <= LOCALTIMESTAMP THEN
        RAISE EXCEPTION 'REQ-C-08: la fecha y hora programadas deben ser futuras.';
    END IF;
    IF p_hito IS NOT NULL THEN
        SELECT TarifaPorPersona INTO v_monto FROM v_hito_con_entrada
        WHERE (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito) = (p_estado, p_municipio, p_parroquia, p_hito);
        IF NOT FOUND THEN
            RAISE EXCEPTION 'REQ-C-08: el hito «%» no requiere credencial o no está disponible.', p_hito;
        END IF;
        IF NOT EXISTS (SELECT 1 FROM hito_horario_visita y
                       WHERE (y.NombreEstado, y.NombreMunicipio, y.NombreParroquia, y.NombreHito) = (p_estado, p_municipio, p_parroquia, p_hito)
                         AND y.DiaSemana = fn_dia_semana(p_fecha_hora)
                         AND p_fecha_hora::time BETWEEN y.HoraApertura AND y.HoraCierre) THEN
            RAISE EXCEPTION 'RR-C-09: «%» no recibe visitas el % a las %.', p_hito, fn_dia_semana(p_fecha_hora), to_char(p_fecha_hora, 'HH24:MI');
        END IF;
        -- Guía de la zona del hito; si no hay, el guía con más credenciales de ese hito; si no, el primero.
        SELECT g.IdUsuario INTO v_validador FROM guia g
        WHERE g.EstadoZona = p_estado AND g.MunicipioZona = p_municipio ORDER BY g.Apellidos LIMIT 1;
        IF v_validador IS NULL THEN
            SELECT g.IdUsuario INTO v_validador FROM guia g WHERE g.EstadoZona = p_estado ORDER BY g.Apellidos LIMIT 1;
        END IF;
        IF v_validador IS NULL THEN
            SELECT g.IdUsuario INTO v_validador FROM guia g ORDER BY g.Apellidos LIMIT 1;
        END IF;
    ELSE
        SELECT s.Precio, fn_tipo_actor(s.IdUsuarioOferente), s.IdUsuarioOferente
        INTO v_monto, v_tipo, v_validador FROM servicio s WHERE s.CodigoServicio = p_codigo_servicio;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'REQ-C-08: el servicio % no existe.', p_codigo_servicio;
        END IF;
        IF v_tipo = 'comercio' THEN
            SELECT HoraApertura, HoraCierre INTO v_abre, v_cierra FROM comercio WHERE IdUsuario = v_validador;
            IF p_fecha_hora::time NOT BETWEEN v_abre AND v_cierra THEN
                RAISE EXCEPTION 'RR-C-10: el comercio atiende de % a %.', to_char(v_abre, 'HH24:MI'), to_char(v_cierra, 'HH24:MI');
            END IF;
        ELSIF v_tipo = 'institucion' THEN
            -- Una institución no valida (RR-C-02): se asigna el validador habitual de ese servicio.
            SELECT c.IdUsuarioValidador INTO v_validador FROM credencial c
            WHERE c.CodigoServicio = p_codigo_servicio GROUP BY 1 ORDER BY count(*) DESC LIMIT 1;
            IF v_validador IS NULL THEN
                SELECT g.IdUsuario INTO v_validador FROM guia g ORDER BY g.Apellidos LIMIT 1;
            END IF;
        END IF;
    END IF;

    INSERT INTO credencial (FechaHoraProgramada, MontoAbonado, CantidadBeneficiarios, TipoDocumento, NumeroDocumento,
                            EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoServicio, IdUsuarioValidador)
    VALUES (p_fecha_hora, round(v_monto * p_beneficiarios, 2), p_beneficiarios, p_tipo_documento, p_numero_documento,
            CASE WHEN p_hito IS NOT NULL THEN p_estado END, CASE WHEN p_hito IS NOT NULL THEN p_municipio END,
            CASE WHEN p_hito IS NOT NULL THEN p_parroquia END, p_hito,
            CASE WHEN p_hito IS NULL THEN p_codigo_servicio END, v_validador)
    RETURNING CodigoCredencial INTO v_codigo;
    RETURN v_codigo;
END;
$$;
COMMENT ON FUNCTION fn_emitir_credencial(TEXT,TEXT,TIMESTAMP,INTEGER,TEXT,TEXT,TEXT,TEXT,TEXT)
    IS 'Emisión de credencial con validador y monto (REQ-C-08 C, RR-C-02, RE-19) · Autoría: Nadibeth Buiz';

-- C.21 · CON-07 (c) · Experiencias vigentes que aplican a una credencial (M-08)
-- Las que incluyen el mismo hito o el mismo servicio de la credencial, o transcurren en una
-- ruta que pasa por ese hito, vigentes en la fecha indicada.
CREATE OR REPLACE FUNCTION fn_con07_experiencias_de_credencial(p_codigo TEXT, p_fecha DATE DEFAULT CURRENT_DATE)
RETURNS TABLE (Titulo TEXT, FechaActivacion DATE, FechaVencimiento DATE, PorcentajeDescuento NUMERIC,
               PrecioConDescuento NUMERIC, NombreRuta TEXT, Guia TEXT, Motivo TEXT)
LANGUAGE sql STABLE AS $$
    WITH c AS (SELECT * FROM credencial WHERE CodigoCredencial = upper(p_codigo))
    SELECT DISTINCT ON (d.Titulo, d.FechaActivacion)
           d.Titulo::TEXT, d.FechaActivacion, d.FechaVencimiento, d.PorcentajeDescuento, d.PrecioConDescuento,
           d.NombreRuta::TEXT, d.Guia,
           CASE WHEN EXISTS (SELECT 1 FROM incluye_servicio s, c WHERE s.CodigoServicio = c.CodigoServicio
                               AND (s.Titulo, s.FechaActivacion) = (d.Titulo, d.FechaActivacion)) THEN 'Incluye este servicio'
                WHEN EXISTS (SELECT 1 FROM incluye_hito h, c WHERE (h.EstadoHito, h.MunicipioHito, h.ParroquiaHito, h.NombreHito)
                               = (c.EstadoHito, c.MunicipioHito, c.ParroquiaHito, c.NombreHito)
                               AND (h.Titulo, h.FechaActivacion) = (d.Titulo, d.FechaActivacion)) THEN 'Incluye este hito'
                ELSE 'Su ruta pasa por este hito' END
    FROM v_experiencia_detalle d, c
    WHERE p_fecha BETWEEN d.FechaActivacion AND d.FechaVencimiento
      AND (EXISTS (SELECT 1 FROM incluye_servicio s WHERE s.CodigoServicio = c.CodigoServicio
                     AND (s.Titulo, s.FechaActivacion) = (d.Titulo, d.FechaActivacion))
        OR EXISTS (SELECT 1 FROM incluye_hito h WHERE (h.EstadoHito, h.MunicipioHito, h.ParroquiaHito, h.NombreHito)
                     = (c.EstadoHito, c.MunicipioHito, c.ParroquiaHito, c.NombreHito)
                     AND (h.Titulo, h.FechaActivacion) = (d.Titulo, d.FechaActivacion))
        OR EXISTS (SELECT 1 FROM etapa e WHERE (e.NombreEstado, e.NombreMunicipio, e.NombreRuta) = (d.EstadoRuta, d.MunicipioRuta, d.NombreRuta)
                     AND (e.EstadoHito, e.MunicipioHito, e.ParroquiaHito, e.NombreHito)
                       = (c.EstadoHito, c.MunicipioHito, c.ParroquiaHito, c.NombreHito)))
    ORDER BY d.Titulo, d.FechaActivacion;
$$;
COMMENT ON FUNCTION fn_con07_experiencias_de_credencial(TEXT, DATE) IS 'CON-07 (c) · Autoría: Nadibeth Buiz';

-- C.22 · Vistas auxiliares de los reportes REP-C-04 (M-18) y REP-C-05 (M-19)
CREATE OR REPLACE VIEW v_rep_c04_necesidades AS
SELECT v.PaisOrigen, a.Especificacion, count(*) AS Visitantes
FROM visitante_accesibilidad a JOIN visitante v USING (TipoDocumento, NumeroDocumento)
GROUP BY v.PaisOrigen, a.Especificacion;
COMMENT ON VIEW v_rep_c04_necesidades IS 'REP-C-04 · Necesidades declaradas por país (M-18) · Autoría: Nadibeth Buiz';

CREATE OR REPLACE VIEW v_rep_c05_canjes_por_hora AS
SELECT c.IdUsuarioValidador, fn_nombre_actor(c.IdUsuarioValidador) AS Validador,
       c.FechaHoraCanje::date AS Fecha, extract(hour FROM c.FechaHoraCanje)::INTEGER AS Hora, count(*) AS Canjes
FROM credencial c
WHERE c.Estatus = 'canjeado'
GROUP BY 1, 2, 3, 4;
COMMENT ON VIEW v_rep_c05_canjes_por_hora IS 'REP-C-05 · Canjes por hora del día (M-19) · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C.23 · VA-C-04 automático: vencimiento diario de credenciales
-- fn_vencer_credenciales (04c) pasa a «vencido» toda credencial «emitida» cuya fecha ya pasó.
-- Aquí se programa para que corra sola todos los días a las 00:05 de Venezuela (04:05 UTC)
-- con pg_cron, la extensión de tareas programadas de PostgreSQL que trae Supabase.
-- Si pg_cron no está activo (Database → Extensions → pg_cron), solo avisa y no falla.
-- Además se ejecuta una vez ahora, para dejar al día las que ya vencieron.
-- ---------------------------------------------------------------------------
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
        PERFORM cron.unschedule(jobid) FROM cron.job WHERE jobname = 'rutas_vencer_credenciales';
        PERFORM cron.schedule('rutas_vencer_credenciales', '5 4 * * *', 'SELECT public.fn_vencer_credenciales()');
        RAISE NOTICE 'VA-C-04 programado con pg_cron: todos los días a las 00:05 de Venezuela.';
    ELSE
        RAISE NOTICE 'pg_cron no está activo: actívalo en Database → Extensions y vuelve a ejecutar este bloque.';
    END IF;
END $$;
SELECT fn_vencer_credenciales() AS credenciales_vencidas_ahora;

-- Verificación: debe devolver 6 funciones y 3 vistas
SELECT (SELECT count(*) FROM pg_proc WHERE proname IN ('fn_registrar_guia','fn_registrar_comercio','fn_registrar_institucion',
        'fn_registrar_funcionario','fn_emitir_credencial','fn_con07_experiencias_de_credencial')) AS funciones,
       (SELECT count(*) FROM pg_views WHERE viewname IN ('v_hito_con_entrada','v_rep_c04_necesidades','v_rep_c05_canjes_por_hora')) AS vistas;