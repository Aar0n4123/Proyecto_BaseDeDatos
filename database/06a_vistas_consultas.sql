-- ============================================================================
-- RutasVenezuela · Segunda entrega · Grupo 5 · UCAB · NRC 17392
-- 06a_vistas_consultas.sql — Vistas, atributos derivados y consultas complejas
-- Requiere: 00 → 05b ejecutados.
--
-- Organización (una sección por autor, cada una independiente):
--   SECCIÓN A · Stephany Trias  · CON-01, CON-04, CON-05, VA-A-02/03/04, RR-A-09 y vistas del módulo A
--   SECCIÓN B · Aaron Rojas     · CON-02, CON-03, CON-06, VA-B-02/03, RR-B-14 b, RR-B-16 y vistas del módulo B
--   SECCIÓN C · Nadibeth Buiz   · CON-07, VA-C-02/03/05 y vistas del módulo C
-- Convención: las consultas que reciben parámetros son FUNCIONES (fn_conXX_ / fn_vaXX_);
-- las que no, VISTAS (v_). Todo con CREATE OR REPLACE: el archivo se puede re-ejecutar.
-- Los reportes (REP-*) están en 06b_reportes.sql.
-- ============================================================================


-- ############################################################################
-- SECCIÓN A · Módulo A · Autoría: Stephany Trias
-- Pendiente: CON-01 (ficha integral del hito), CON-04 (valoraciones de una ruta),
-- CON-05 (recursos RA cercanos), VA-A-02/03/04 y la vista de evaluaciones con
-- RecorridoVerificado (RR-A-09).
-- ############################################################################


-- ############################################################################
-- SECCIÓN B · Módulo B · Autoría: Aaron Rojas
-- Pendiente: CON-02 (rutas por categoría y territorio), CON-03 (servicios a lo
-- largo del recorrido), CON-06 (paradas y estado de sus vías), VA-B-02/03 y las
-- vistas de los derivados DuracionEstimada, Desnivel y DisponibleTransbordo.
-- ############################################################################


-- ############################################################################
-- SECCIÓN C · Módulo C · Autoría: Nadibeth Buiz
-- ############################################################################

-- ---------------------------------------------------------------------------
-- C.0 Función auxiliar: nombre visible de cualquier usuario (categoría USUARIO)
-- La categoría no tiene un nombre común: cada superclase guarda el suyo. Esta
-- función lo resuelve en un solo lugar para que las vistas no repitan la lógica.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_nombre_actor(p_idusuario INTEGER)
RETURNS TEXT LANGUAGE sql STABLE AS $$
    SELECT coalesce(
        (SELECT Nombres || ' ' || Apellidos FROM visitante   WHERE IdUsuario = p_idusuario),
        (SELECT Nombres || ' ' || Apellidos FROM guia        WHERE IdUsuario = p_idusuario),
        (SELECT RazonSocial                 FROM comercio    WHERE IdUsuario = p_idusuario),
        (SELECT DenominacionOficial         FROM institucion WHERE IdUsuario = p_idusuario),
        (SELECT Nombres || ' ' || Apellidos FROM funcionario WHERE IdUsuario = p_idusuario));
$$;
COMMENT ON FUNCTION fn_nombre_actor(INTEGER) IS 'Auxiliar del módulo C · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C.1 v_usuario_actor · Cada cuenta con su tipo de actor e identificador natural
-- (REQ-C-01). Demuestra la categoría USUARIO: una fila por cuenta, y RR-C-01
-- garantiza que cada una pertenece a exactamente un actor.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_usuario_actor AS
SELECT u.IdUsuario,
       fn_tipo_actor(u.IdUsuario) AS TipoActor,
       coalesce(v.TipoDocumento || ' ' || v.NumeroDocumento,
                g.NumeroRTN || ' / ' || g.CodigoLicencia,
                c.RIFComercio, i.RIFInstitucion, f.CedulaFuncionario) AS Identificador,
       fn_nombre_actor(u.IdUsuario) AS Nombre
FROM usuario u
LEFT JOIN visitante   v ON v.IdUsuario = u.IdUsuario
LEFT JOIN guia        g ON g.IdUsuario = u.IdUsuario
LEFT JOIN comercio    c ON c.IdUsuario = u.IdUsuario
LEFT JOIN institucion i ON i.IdUsuario = u.IdUsuario
LEFT JOIN funcionario f ON f.IdUsuario = u.IdUsuario;
COMMENT ON VIEW v_usuario_actor IS 'REQ-C-01 · Cuentas con su tipo de actor · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C.2 v_visitante_perfil · Perfil del visitante con su accesibilidad y actividad (REQ-C-02, M-03)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_visitante_perfil AS
SELECT v.TipoDocumento, v.NumeroDocumento, v.Nombres, v.Apellidos, v.PaisOrigen, v.IdiomaNativo,
       v.TelefonoEmergencia, v.GrupoSanguineo, v.IdUsuario,
       (SELECT string_agg(a.Especificacion, '; ' ORDER BY a.Especificacion)
          FROM visitante_accesibilidad a
         WHERE (a.TipoDocumento, a.NumeroDocumento) = (v.TipoDocumento, v.NumeroDocumento)) AS Accesibilidad,
       (SELECT count(*) FROM credencial c
         WHERE (c.TipoDocumento, c.NumeroDocumento) = (v.TipoDocumento, v.NumeroDocumento)) AS Credenciales,
       (SELECT count(*) FROM recorrido r
         WHERE (r.TipoDocumento, r.NumeroDocumento) = (v.TipoDocumento, v.NumeroDocumento)) AS Recorridos,
       (SELECT count(*) FROM evaluacion e
         WHERE (e.TipoDocumento, e.NumeroDocumento) = (v.TipoDocumento, v.NumeroDocumento)) AS Evaluaciones
FROM visitante v;
COMMENT ON VIEW v_visitante_perfil IS 'REQ-C-02 · Perfil del visitante · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C.3 v_guia_ficha · Ficha del guía: idiomas, especialidades, zona, rutas y servicios
-- (REQ-C-03, M-04). Los multivaluados se muestran agregados con string_agg.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_guia_ficha AS
SELECT g.NumeroRTN, g.CodigoLicencia, g.Nombres, g.Apellidos, g.Acreditacion,
       g.AniosTrayectoria, g.TarifaHoraria, g.EstadoZona, g.MunicipioZona, g.IdUsuario,
       (SELECT string_agg(Idioma, ', ' ORDER BY Idioma) FROM guia_idioma i
         WHERE (i.NumeroRTN, i.CodigoLicencia) = (g.NumeroRTN, g.CodigoLicencia)) AS Idiomas,
       (SELECT string_agg(Especialidad, ', ' ORDER BY Especialidad) FROM guia_especialidad s
         WHERE (s.NumeroRTN, s.CodigoLicencia) = (g.NumeroRTN, g.CodigoLicencia)) AS Especialidades,
       (SELECT string_agg(a.NombreRuta, ' · ' ORDER BY a.NombreRuta) FROM adscrito_a a
         WHERE (a.NumeroRTN, a.CodigoLicencia) = (g.NumeroRTN, g.CodigoLicencia)) AS RutasAdscritas,
       (SELECT count(*) FROM servicio sv WHERE sv.IdUsuarioOferente = g.IdUsuario) AS ServiciosOfrecidos,
       (SELECT count(*) FROM experiencia x
         WHERE (x.NumeroRTN, x.CodigoLicencia) = (g.NumeroRTN, g.CodigoLicencia)) AS ExperienciasDirigidas
FROM guia g;
COMMENT ON VIEW v_guia_ficha IS 'REQ-C-03 · Ficha del guía · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C.4 v_comercio_ficha · Comercio con sus servicios y experiencias promovidas (REQ-C-04, M-05)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_comercio_ficha AS
SELECT c.RIFComercio, c.RazonSocial, c.CategoriaComercial, c.Aforo, c.NumeroPermisoSanitario,
       c.HoraApertura, c.HoraCierre, c.IdUsuario,
       (SELECT count(*) FROM servicio s WHERE s.IdUsuarioOferente = c.IdUsuario) AS Servicios,
       (SELECT count(*) FROM experiencia x WHERE x.RIFComercio = c.RIFComercio) AS ExperienciasPromovidas,
       (SELECT count(*) FROM experiencia x WHERE x.RIFComercio = c.RIFComercio
           AND CURRENT_DATE BETWEEN x.FechaActivacion AND x.FechaVencimiento) AS ExperienciasVigentes
FROM comercio c;
COMMENT ON VIEW v_comercio_ficha IS 'REQ-C-04 · Ficha del comercio · Autoría: Nadibeth Buiz';
-- (La cuenta bancaria no se expone en la vista: es un dato sensible y solo la ve su dueño.)

-- ---------------------------------------------------------------------------
-- C.5 v_institucion_funcionarios · Institución, su enlace y la actividad de sus funcionarios
-- (REQ-C-05, REQ-C-09, M-20)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_institucion_funcionarios AS
SELECT i.RIFInstitucion, i.DenominacionOficial, i.NivelTerritorial, i.DecretoAdscripcion,
       i.CedulaEnlace, e.Nombres || ' ' || e.Apellidos AS FuncionarioEnlace, e.Cargo AS CargoEnlace,
       (SELECT count(*) FROM funcionario f WHERE f.RIFInstitucion = i.RIFInstitucion) AS Funcionarios,
       (SELECT count(*) FROM gestiona g JOIN funcionario f ON f.CedulaFuncionario = g.CedulaFuncionario
         WHERE f.RIFInstitucion = i.RIFInstitucion) AS IncidenciasGestionadas,
       (SELECT count(*) FROM gestiona g JOIN funcionario f ON f.CedulaFuncionario = g.CedulaFuncionario
                                        JOIN incidencia n ON n.NumeroReporte = g.NumeroReporte
         WHERE f.RIFInstitucion = i.RIFInstitucion AND n.Estatus = 'activo') AS IncidenciasActivas
FROM institucion i
JOIN funcionario e ON e.CedulaFuncionario = i.CedulaEnlace;
COMMENT ON VIEW v_institucion_funcionarios IS 'REQ-C-05 y REQ-C-09 · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C.6 v_servicio_oferente · Servicios con el tipo y el nombre de su oferente (REQ-C-06)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_servicio_oferente AS
SELECT s.CodigoServicio, s.NombreServicio, s.Tipologia, s.Descripcion, s.Precio,
       s.Latitud, s.Longitud, s.Elevacion, s.IdUsuarioOferente,
       fn_tipo_actor(s.IdUsuarioOferente)  AS TipoOferente,
       fn_nombre_actor(s.IdUsuarioOferente) AS Oferente,
       (SELECT count(*) FROM credencial c WHERE c.CodigoServicio = s.CodigoServicio
           AND c.Estatus <> 'cancelado') AS Reservas,
       (SELECT count(*) FROM incluye_servicio x WHERE x.CodigoServicio = s.CodigoServicio) AS EnExperiencias
FROM servicio s;
COMMENT ON VIEW v_servicio_oferente IS 'REQ-C-06 · Servicios por oferente · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C.7 v_experiencia_detalle · Experiencias con su precio final, vigencia y contenido (REQ-C-07)
-- EstadoVigencia se calcula con la fecha de hoy: próxima, vigente o vencida.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_experiencia_detalle AS
SELECT x.Titulo, x.FechaActivacion, x.FechaVencimiento, x.Descripcion,
       x.PrecioTotal, x.PorcentajeDescuento,
       round(x.PrecioTotal * (100 - x.PorcentajeDescuento) / 100, 2) AS PrecioConDescuento,
       x.CupoMaximo, x.CodigoPromocional,
       CASE WHEN CURRENT_DATE < x.FechaActivacion THEN 'próxima'
            WHEN CURRENT_DATE > x.FechaVencimiento THEN 'vencida'
            ELSE 'vigente' END AS EstadoVigencia,
       CASE WHEN CURRENT_DATE BETWEEN x.FechaActivacion AND x.FechaVencimiento
            THEN x.FechaVencimiento - CURRENT_DATE END AS DiasRestantes,   -- solo si está vigente
       x.EstadoRuta, x.MunicipioRuta, x.NombreRuta,
       g.Nombres || ' ' || g.Apellidos AS Guia,
       c.RazonSocial AS ComercioPromotor,
       (SELECT string_agg(h.NombreHito, ' · ' ORDER BY h.NombreHito) FROM incluye_hito h
         WHERE (h.Titulo, h.FechaActivacion) = (x.Titulo, x.FechaActivacion)) AS HitosIncluidos,
       (SELECT string_agg(s.NombreServicio, ' · ' ORDER BY s.NombreServicio)
          FROM incluye_servicio i JOIN servicio s ON s.CodigoServicio = i.CodigoServicio
         WHERE (i.Titulo, i.FechaActivacion) = (x.Titulo, x.FechaActivacion)) AS ServiciosIncluidos
FROM experiencia x
JOIN guia g ON (g.NumeroRTN, g.CodigoLicencia) = (x.NumeroRTN, x.CodigoLicencia)
LEFT JOIN comercio c ON c.RIFComercio = x.RIFComercio;
COMMENT ON VIEW v_experiencia_detalle IS 'REQ-C-07 · Experiencias con vigencia y precio final · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C.8 v_credencial_detalle · Credenciales con su visitante, objeto y validador (REQ-C-08, M-07)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_credencial_detalle AS
SELECT c.CodigoCredencial, c.Estatus, c.FechaHoraProgramada, c.FechaHoraCanje,
       c.CantidadBeneficiarios, c.MontoAbonado,
       c.TipoDocumento, c.NumeroDocumento, v.Nombres || ' ' || v.Apellidos AS Visitante,
       CASE WHEN c.NombreHito IS NOT NULL THEN 'hito' ELSE 'servicio' END AS TipoObjeto,
       coalesce(c.NombreHito, s.NombreServicio) AS Objeto,
       coalesce(c.EstadoHito, NULL) AS EstadoHito, c.MunicipioHito, c.ParroquiaHito, c.NombreHito,
       c.CodigoServicio,
       c.IdUsuarioValidador, fn_tipo_actor(c.IdUsuarioValidador) AS TipoValidador,
       fn_nombre_actor(c.IdUsuarioValidador) AS Validador
FROM credencial c
JOIN visitante v ON (v.TipoDocumento, v.NumeroDocumento) = (c.TipoDocumento, c.NumeroDocumento)
LEFT JOIN servicio s ON s.CodigoServicio = c.CodigoServicio;
COMMENT ON VIEW v_credencial_detalle IS 'REQ-C-08 · Credenciales con detalle · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C.9 v_credenciales_del_dia · Lo que cada validador tiene asignado para HOY (REQ-C-08 R, M-08)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_credenciales_del_dia AS
SELECT Validador, TipoValidador, IdUsuarioValidador, CodigoCredencial, Estatus,
       FechaHoraProgramada::time AS HoraProgramada, Visitante, TipoObjeto, Objeto,
       CantidadBeneficiarios
FROM v_credencial_detalle
WHERE FechaHoraProgramada::date = CURRENT_DATE;
COMMENT ON VIEW v_credenciales_del_dia IS 'REQ-C-08 · Credenciales del día por validador · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C.10 CON-07 (a) · ¿Es auténtica y válida hoy una credencial?
-- Solo CONSULTA (no canjea; el canje en un paso es fn_canjear_credencial, VA-C-01).
-- Auténtica = el código existe. Válida = estatus «emitido» y programada para la fecha
-- indicada (hoy por defecto). Si no es válida, explica el motivo.
-- Uso: SELECT * FROM fn_con07_validar_credencial('CR-RV0000001');
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_con07_validar_credencial(p_codigo TEXT, p_fecha DATE DEFAULT CURRENT_DATE)
RETURNS TABLE (Codigo TEXT, Autentica BOOLEAN, ValidaHoy BOOLEAN, Motivo TEXT, Estatus TEXT,
               FechaHoraProgramada TIMESTAMP, Visitante TEXT, TipoObjeto TEXT, Objeto TEXT,
               Beneficiarios INTEGER, Validador TEXT)
LANGUAGE plpgsql STABLE AS $$
DECLARE r RECORD;
BEGIN
    SELECT * INTO r FROM v_credencial_detalle d WHERE d.CodigoCredencial = p_codigo;
    IF NOT FOUND THEN
        RETURN QUERY SELECT p_codigo, FALSE, FALSE, 'La credencial no existe: no es auténtica.'::TEXT,
                            NULL::TEXT, NULL::TIMESTAMP, NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::INTEGER, NULL::TEXT;
        RETURN;
    END IF;
    RETURN QUERY SELECT
        r.CodigoCredencial::TEXT, TRUE,
        (r.Estatus = 'emitido' AND r.FechaHoraProgramada::date = p_fecha),
        CASE
            WHEN r.Estatus = 'canjeado'  THEN 'Ya fue canjeada el ' || to_char(r.FechaHoraCanje, 'DD/MM/YYYY HH24:MI') || '.'
            WHEN r.Estatus = 'cancelado' THEN 'Fue cancelada por el visitante.'
            WHEN r.Estatus = 'vencido'   THEN 'Venció sin canjearse.'
            WHEN r.FechaHoraProgramada::date > p_fecha THEN 'Es para una fecha futura (' || to_char(r.FechaHoraProgramada, 'DD/MM/YYYY') || ').'
            WHEN r.FechaHoraProgramada::date < p_fecha THEN 'Su fecha ya pasó (' || to_char(r.FechaHoraProgramada, 'DD/MM/YYYY') || ').'
            ELSE 'Válida: está emitida y programada para hoy a las ' || to_char(r.FechaHoraProgramada, 'HH24:MI') || '.'
        END,
        r.Estatus::TEXT, r.FechaHoraProgramada, r.Visitante, r.TipoObjeto, r.Objeto::TEXT,
        r.CantidadBeneficiarios, r.Validador;
END;
$$;
COMMENT ON FUNCTION fn_con07_validar_credencial(TEXT, DATE) IS 'CON-07 (a) · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C.11 CON-07 (b) · ¿Qué experiencias promocionales vigentes aplican a un recorrido?
-- Las que transcurren en la ruta del recorrido y están vigentes en la fecha indicada
-- (FechaActivación ≤ fecha ≤ FechaVencimiento).
-- Uso: SELECT * FROM fn_con07_experiencias_vigentes('Distrito Capital','Libertador','Ruta del Libertador en el Centro Histórico');
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_con07_experiencias_vigentes(p_estado TEXT, p_municipio TEXT, p_ruta TEXT,
                                                          p_fecha DATE DEFAULT CURRENT_DATE)
RETURNS TABLE (Titulo TEXT, FechaActivacion DATE, FechaVencimiento DATE, PrecioTotal NUMERIC,
               PorcentajeDescuento NUMERIC, PrecioConDescuento NUMERIC, CodigoPromocional TEXT,
               Guia TEXT, ComercioPromotor TEXT, HitosIncluidos TEXT, ServiciosIncluidos TEXT)
LANGUAGE sql STABLE AS $$
    SELECT d.Titulo, d.FechaActivacion, d.FechaVencimiento, d.PrecioTotal, d.PorcentajeDescuento,
           d.PrecioConDescuento, d.CodigoPromocional, d.Guia, d.ComercioPromotor,
           d.HitosIncluidos, d.ServiciosIncluidos
    FROM v_experiencia_detalle d
    WHERE d.EstadoRuta = p_estado AND d.MunicipioRuta = p_municipio AND d.NombreRuta = p_ruta
      AND p_fecha BETWEEN d.FechaActivacion AND d.FechaVencimiento
    ORDER BY d.PorcentajeDescuento DESC, d.PrecioConDescuento;
$$;
COMMENT ON FUNCTION fn_con07_experiencias_vigentes(TEXT, TEXT, TEXT, DATE) IS 'CON-07 (b) · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C.12 VA-C-02 · Buscador de guías para una ruta
-- Guías adscritos a la ruta o asignados a su municipio; primero los que hablan el
-- idioma del visitante, luego por especialidad, años de trayectoria y tarifa.
-- Uso: SELECT * FROM fn_vac02_buscar_guias('Mérida','Libertador','Mérida de los Caballeros','italiano');
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_vac02_buscar_guias(p_estado TEXT, p_municipio TEXT, p_ruta TEXT,
                                                 p_idioma TEXT, p_especialidad TEXT DEFAULT NULL)
RETURNS TABLE (Posicion BIGINT, Guia TEXT, NumeroRTN TEXT, CodigoLicencia TEXT, HablaSuIdioma BOOLEAN,
               Idiomas TEXT, Especialidades TEXT, AniosTrayectoria INTEGER, TarifaHoraria NUMERIC,
               Vinculo TEXT)
LANGUAGE sql STABLE AS $$
    SELECT row_number() OVER (ORDER BY habla DESC, espec DESC, f.AniosTrayectoria DESC, f.TarifaHoraria),
           f.Nombres || ' ' || f.Apellidos, f.NumeroRTN::TEXT, f.CodigoLicencia::TEXT, habla,
           f.Idiomas, f.Especialidades, f.AniosTrayectoria, f.TarifaHoraria, vinculo
    FROM (
        SELECT g.*,
               EXISTS (SELECT 1 FROM guia_idioma i
                       WHERE (i.NumeroRTN, i.CodigoLicencia) = (g.NumeroRTN, g.CodigoLicencia)
                         AND lower(i.Idioma) = lower(p_idioma)) AS habla,
               (p_especialidad IS NOT NULL AND EXISTS (SELECT 1 FROM guia_especialidad s
                       WHERE (s.NumeroRTN, s.CodigoLicencia) = (g.NumeroRTN, g.CodigoLicencia)
                         AND s.Especialidad ILIKE '%' || p_especialidad || '%')) AS espec,
               CASE WHEN EXISTS (SELECT 1 FROM adscrito_a a
                                 WHERE (a.NumeroRTN, a.CodigoLicencia) = (g.NumeroRTN, g.CodigoLicencia)
                                   AND (a.EstadoRuta, a.MunicipioRuta, a.NombreRuta) = (p_estado, p_municipio, p_ruta))
                    THEN 'adscrito a la ruta' ELSE 'asignado al municipio' END AS vinculo
        FROM v_guia_ficha g
        WHERE EXISTS (SELECT 1 FROM adscrito_a a
                      WHERE (a.NumeroRTN, a.CodigoLicencia) = (g.NumeroRTN, g.CodigoLicencia)
                        AND (a.EstadoRuta, a.MunicipioRuta, a.NombreRuta) = (p_estado, p_municipio, p_ruta))
           OR (g.EstadoZona, g.MunicipioZona) = (p_estado, p_municipio)
    ) f
    ORDER BY 1;
$$;
COMMENT ON FUNCTION fn_vac02_buscar_guias(TEXT, TEXT, TEXT, TEXT, TEXT) IS 'VA-C-02 · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C.13 VA-C-03 · Experiencias sugeridas al iniciar un recorrido
-- Para un recorrido (visitante + fecha de inicio), las experiencias vigentes ese día
-- sobre su ruta, primero las dirigidas por guías que hablan el idioma del visitante.
-- Uso: SELECT * FROM fn_vac03_experiencias_sugeridas('cédula','V-20456789','2026-12-03 08:10');
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_vac03_experiencias_sugeridas(p_tipo_doc TEXT, p_num_doc TEXT, p_inicio TIMESTAMP)
RETURNS TABLE (Titulo TEXT, Ruta TEXT, Guia TEXT, GuiaHablaSuIdioma BOOLEAN, IdiomaVisitante TEXT,
               PrecioConDescuento NUMERIC, PorcentajeDescuento NUMERIC, CodigoPromocional TEXT,
               FechaVencimiento DATE)
LANGUAGE sql STABLE AS $$
    SELECT x.Titulo, x.NombreRuta, g.Nombres || ' ' || g.Apellidos,
           EXISTS (SELECT 1 FROM guia_idioma i
                   WHERE (i.NumeroRTN, i.CodigoLicencia) = (g.NumeroRTN, g.CodigoLicencia)
                     AND lower(i.Idioma) = lower(v.IdiomaNativo)) AS habla,
           v.IdiomaNativo,
           round(x.PrecioTotal * (100 - x.PorcentajeDescuento) / 100, 2), x.PorcentajeDescuento,
           x.CodigoPromocional, x.FechaVencimiento
    FROM recorrido r
    JOIN visitante v   ON (v.TipoDocumento, v.NumeroDocumento) = (r.TipoDocumento, r.NumeroDocumento)
    JOIN experiencia x ON (x.EstadoRuta, x.MunicipioRuta, x.NombreRuta) = (r.EstadoRuta, r.MunicipioRuta, r.NombreRuta)
    JOIN guia g        ON (g.NumeroRTN, g.CodigoLicencia) = (x.NumeroRTN, x.CodigoLicencia)
    WHERE r.TipoDocumento = p_tipo_doc AND r.NumeroDocumento = p_num_doc AND r.FechaHoraInicio = p_inicio
      AND p_inicio::date BETWEEN x.FechaActivacion AND x.FechaVencimiento
    ORDER BY habla DESC, x.PorcentajeDescuento DESC;
$$;
COMMENT ON FUNCTION fn_vac03_experiencias_sugeridas(TEXT, TEXT, TIMESTAMP) IS 'VA-C-03 · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- C.14 VA-C-05 · Bandeja de trabajo del funcionario (M-21)
-- Tres secciones en una sola consulta:
--   1 · Reportes preliminares por confirmar, por severidad y antigüedad.
--   2 · Incidencias activas que él gestiona; VenceEnTresDias marca las que vencen
--       en los próximos 3 días (para prorrogar o cerrar). La fecha vigente es la
--       mayor entre la estimada original y la última prórroga (RE-17, RE-18).
--   3 · Historial de las incidencias gestionadas por los funcionarios de su institución.
-- Uso: SELECT * FROM fn_vac05_bandeja_funcionario('V-11987654');
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_vac05_bandeja_funcionario(p_cedula TEXT, p_hoy TIMESTAMP DEFAULT LOCALTIMESTAMP)
RETURNS TABLE (Seccion INTEGER, NombreSeccion TEXT, NumeroReporte INTEGER, Severidad TEXT, Estatus TEXT,
               Afecta TEXT, Narrativa TEXT, FechaHoraDeteccion TIMESTAMP, FechaResolucionVigente TIMESTAMP,
               VenceEnTresDias BOOLEAN, Gestor TEXT, FechaHoraCierre TIMESTAMP)
LANGUAGE sql STABLE AS $$
    WITH inc AS (
        SELECT i.*,
               coalesce('Hito: ' || i.NombreHito, 'Tramo: ' || i.CodigoVia || '-' || i.NumeroTramo) AS afecta,
               GREATEST(i.FechaEstimadaResolucion,
                        (SELECT max(p.NuevaFechaResolucion) FROM prorroga p WHERE p.NumeroReporte = i.NumeroReporte)) AS vigente,
               g.CedulaFuncionario AS gestor, g.FechaHoraCierre AS cierre,
               CASE i.Severidad WHEN 'crítico' THEN 1 WHEN 'medio' THEN 2 ELSE 3 END AS orden_sev
        FROM incidencia i LEFT JOIN gestiona g ON g.NumeroReporte = i.NumeroReporte
    ), yo AS (SELECT RIFInstitucion FROM funcionario WHERE CedulaFuncionario = p_cedula)
    SELECT b.s, b.ns, b.nr, b.sev, b.est, b.af, b.narr, b.det, b.vig, b.vence, b.gest, b.cie
    FROM (
        SELECT 1 AS s, 'Por confirmar'::TEXT AS ns, NumeroReporte AS nr, Severidad::TEXT AS sev, Estatus::TEXT AS est,
               afecta AS af, Narrativa AS narr, FechaHoraDeteccion AS det, vigente AS vig, NULL::BOOLEAN AS vence,
               NULL::TEXT AS gest, NULL::TIMESTAMP AS cie, orden_sev AS o
        FROM inc WHERE Estatus = 'preliminar'
        UNION ALL
        SELECT 2, 'En mi gestión', NumeroReporte, Severidad, Estatus, afecta, Narrativa,
               FechaHoraDeteccion, vigente, vigente <= p_hoy + INTERVAL '3 days',
               (SELECT Nombres || ' ' || Apellidos FROM funcionario WHERE CedulaFuncionario = gestor), NULL, orden_sev
        FROM inc WHERE Estatus = 'activo' AND gestor = p_cedula
        UNION ALL
        SELECT 3, 'Historial de mi institución', inc.NumeroReporte, Severidad, Estatus, afecta, Narrativa,
               FechaHoraDeteccion, vigente, NULL, f.Nombres || ' ' || f.Apellidos, cierre, orden_sev
        FROM inc JOIN funcionario f ON f.CedulaFuncionario = inc.gestor
        WHERE f.RIFInstitucion = (SELECT RIFInstitucion FROM yo)
    ) b
    -- Por sección; dentro de cada una, primero lo más grave y luego lo más antiguo.
    ORDER BY b.s, b.o, b.det;
$$;
COMMENT ON FUNCTION fn_vac05_bandeja_funcionario(TEXT, TIMESTAMP) IS 'VA-C-05 · Autoría: Nadibeth Buiz';