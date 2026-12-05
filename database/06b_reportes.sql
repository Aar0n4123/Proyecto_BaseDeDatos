-- ============================================================================
-- RutasVenezuela · Segunda entrega · Grupo 5 · UCAB · NRC 17392
-- 06b_reportes.sql — Reportes estratégicos (14: REP-A-01..05, REP-B-01..04, REP-C-01..05)
-- Requiere: 00 → 06a ejecutados.
--
-- Cada reporte es una VISTA con las columnas de «Datos de salida» de la primera
-- entrega (sección 3). Los filtros del reporte (período, territorio, validador…)
-- son columnas de la vista: la aplicación los aplica con WHERE, así una sola
-- vista sirve para la pantalla y para «Exportar PDF».
--   SECCIÓN A · Stephany Trias  · REP-A-01 a REP-A-05
--   SECCIÓN B · Aaron Rojas     · REP-B-01 a REP-B-04
--   SECCIÓN C · Nadibeth Buiz   · REP-C-01 a REP-C-05
-- ============================================================================


-- ############################################################################
-- SECCIÓN A · Módulo A · Autoría: Stephany Trias
-- Pendiente: REP-A-01 (conservación de hitos), REP-A-02 (mejor y peor evaluados),
-- REP-A-03 (afluencia de visitas), REP-A-04 (eventos por región y mes),
-- REP-A-05 (recorridos completados y abandonados).
-- ############################################################################


-- ############################################################################
-- SECCIÓN B · Módulo B · Autoría: Aaron Rojas
-- Pendiente: REP-B-01 (incidencias y tiempos de resolución), REP-B-02 (tramos con
-- más cierres), REP-B-03 (estado de paradas y transbordos), REP-B-04 (demanda de rutas).
-- ############################################################################


-- ############################################################################
-- SECCIÓN C · Módulo C · Autoría: Nadibeth Buiz
-- ############################################################################

-- ---------------------------------------------------------------------------
-- REP-C-01 · Afluencia y recaudación por hito (M-15) · Rol: institución
-- ¿Cuántas credenciales y beneficiarios recibió cada hito por mes, cuánto se
-- recaudó y qué porcentaje se canjeó?
-- % de canje = canjeadas / (emitidas − canceladas): una cancelada nunca iba a usarse.
-- Recaudado = monto de las credenciales no canceladas.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_rep_c01_afluencia_hito AS
SELECT c.EstadoHito AS Estado, c.MunicipioHito AS Municipio, c.ParroquiaHito AS Parroquia, c.NombreHito AS Hito,
       to_char(date_trunc('month', c.FechaHoraProgramada), 'YYYY-MM') AS Mes,
       count(*)                                          AS CredencialesEmitidas,
       count(*) FILTER (WHERE c.Estatus = 'canjeado')    AS Canjeadas,
       count(*) FILTER (WHERE c.Estatus = 'cancelado')   AS Canceladas,
       count(*) FILTER (WHERE c.Estatus = 'vencido')     AS Vencidas,
       count(*) FILTER (WHERE c.Estatus = 'emitido')     AS Pendientes,
       coalesce(sum(c.CantidadBeneficiarios) FILTER (WHERE c.Estatus = 'canjeado'), 0) AS BeneficiariosAtendidos,
       coalesce(sum(c.MontoAbonado) FILTER (WHERE c.Estatus <> 'cancelado'), 0)        AS MontoRecaudado,
       round(100.0 * count(*) FILTER (WHERE c.Estatus = 'canjeado')
             / nullif(count(*) FILTER (WHERE c.Estatus <> 'cancelado'), 0), 1)          AS PorcentajeCanje
FROM credencial c
WHERE c.NombreHito IS NOT NULL
GROUP BY 1, 2, 3, 4, 5;
COMMENT ON VIEW v_rep_c01_afluencia_hito IS 'REP-C-01 · Afluencia y recaudación por hito · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- REP-C-02 · Demanda de servicios en ruta (M-16) · Rol: institución, comercio, guía
-- ¿Qué tipologías se reservan más, de qué oferentes y con qué ingresos?
-- Reservas = credenciales del servicio que no fueron canceladas.
-- IdUsuarioOferente queda como columna para que cada oferente vea solo lo suyo.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_rep_c02_demanda_servicios AS
SELECT to_char(date_trunc('month', c.FechaHoraProgramada), 'YYYY-MM') AS Periodo,
       s.Tipologia, fn_tipo_actor(s.IdUsuarioOferente) AS TipoOferente,
       coalesce(co.RIFComercio, g.NumeroRTN || ' / ' || g.CodigoLicencia, i.RIFInstitucion) AS IdentificadorOferente,
       fn_nombre_actor(s.IdUsuarioOferente) AS Oferente, s.IdUsuarioOferente,
       s.CodigoServicio, s.NombreServicio AS Servicio,
       count(*)                     AS Reservas,
       sum(c.CantidadBeneficiarios) AS Beneficiarios,
       sum(c.MontoAbonado)          AS MontoAbonado
FROM credencial c
JOIN servicio s ON s.CodigoServicio = c.CodigoServicio
LEFT JOIN comercio co   ON co.IdUsuario = s.IdUsuarioOferente
LEFT JOIN guia g        ON g.IdUsuario  = s.IdUsuarioOferente
LEFT JOIN institucion i ON i.IdUsuario  = s.IdUsuarioOferente
WHERE c.Estatus <> 'cancelado'
GROUP BY 1, 2, 3, 4, 5, 6, 7, 8;
COMMENT ON VIEW v_rep_c02_demanda_servicios IS 'REP-C-02 · Demanda de servicios en ruta · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- REP-C-03 · Desempeño de guías (M-17) · Rol: administrador, visitante
-- ¿Qué guías dirigen más experiencias, en qué rutas están adscritos y cómo
-- califican los visitantes esas rutas?
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_rep_c03_desempeno_guias AS
SELECT f.NumeroRTN, f.CodigoLicencia, f.Nombres, f.Apellidos, f.Idiomas, f.Especialidades,
       f.MunicipioZona || ', ' || f.EstadoZona AS Zona,
       f.RutasAdscritas,
       f.ExperienciasDirigidas AS ExperienciasTotales,
       (SELECT count(*) FROM experiencia x
         WHERE (x.NumeroRTN, x.CodigoLicencia) = (f.NumeroRTN, f.CodigoLicencia)
           AND CURRENT_DATE BETWEEN x.FechaActivacion AND x.FechaVencimiento) AS ExperienciasVigentes,
       ev.Evaluaciones, ev.CalificacionPromedio, ev.SeguridadPromedio
FROM v_guia_ficha f
LEFT JOIN LATERAL (
    SELECT count(*) AS Evaluaciones,
           round(avg(e.Calificacion), 2)    AS CalificacionPromedio,
           round(avg(e.IndiceSeguridad), 2) AS SeguridadPromedio
    FROM adscrito_a a
    JOIN evaluacion e ON (e.EstadoRuta, e.MunicipioRuta, e.NombreRuta) = (a.EstadoRuta, a.MunicipioRuta, a.NombreRuta)
    WHERE (a.NumeroRTN, a.CodigoLicencia) = (f.NumeroRTN, f.CodigoLicencia)
) ev ON TRUE;
COMMENT ON VIEW v_rep_c03_desempeno_guias IS 'REP-C-03 · Desempeño de guías · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- REP-C-04 · Perfil de visitantes y accesibilidad (M-18) · Rol: institución
-- ¿De qué países vienen, qué idiomas hablan y qué necesidades de accesibilidad declaran?
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_rep_c04_perfil_visitantes AS
SELECT v.PaisOrigen, v.IdiomaNativo,
       count(*) AS Visitantes,
       count(*) FILTER (WHERE EXISTS (SELECT 1 FROM visitante_accesibilidad a
                                      WHERE (a.TipoDocumento, a.NumeroDocumento) = (v.TipoDocumento, v.NumeroDocumento)))
           AS ConAccesibilidad,
       (SELECT string_agg(a.Especificacion, '; ' ORDER BY a.Especificacion)
          FROM visitante_accesibilidad a JOIN visitante w
            ON (w.TipoDocumento, w.NumeroDocumento) = (a.TipoDocumento, a.NumeroDocumento)
         WHERE w.PaisOrigen = v.PaisOrigen AND w.IdiomaNativo = v.IdiomaNativo) AS NecesidadesDeclaradas
FROM visitante v
GROUP BY v.PaisOrigen, v.IdiomaNativo;
COMMENT ON VIEW v_rep_c04_perfil_visitantes IS 'REP-C-04 · Perfil de visitantes y accesibilidad · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- REP-C-05 · Control de validaciones (M-19) · Rol: comercio, guía (como validadores)
-- ¿Cuántas credenciales asignadas a un validador se canjearon, siguen pendientes o
-- vencieron sin uso en un período? Hora pico = hora del día con más canjes (moda).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_rep_c05_control_validaciones AS
SELECT c.IdUsuarioValidador, fn_tipo_actor(c.IdUsuarioValidador) AS TipoValidador,
       fn_nombre_actor(c.IdUsuarioValidador) AS Validador,
       c.FechaHoraProgramada::date AS Fecha,
       count(*)                                        AS Asignadas,
       count(*) FILTER (WHERE c.Estatus = 'canjeado')  AS Canjeadas,
       count(*) FILTER (WHERE c.Estatus = 'emitido')   AS Pendientes,
       count(*) FILTER (WHERE c.Estatus = 'vencido')   AS Vencidas,
       count(*) FILTER (WHERE c.Estatus = 'cancelado') AS Canceladas,
       coalesce(sum(c.CantidadBeneficiarios) FILTER (WHERE c.Estatus = 'canjeado'), 0) AS BeneficiariosAtendidos,
       to_char(make_time((mode() WITHIN GROUP (ORDER BY extract(hour FROM c.FechaHoraCanje)))::int, 0, 0), 'HH24:00')
           AS HoraPico
FROM credencial c
GROUP BY 1, 2, 3, 4;
COMMENT ON VIEW v_rep_c05_control_validaciones IS 'REP-C-05 · Control de validaciones · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- VERIFICACIÓN del módulo C (lo último que muestra Supabase)
-- Esperado: vistas_modulo_c = 14 · funciones_consulta_c = 6
-- ---------------------------------------------------------------------------
SELECT
  (SELECT count(*) FROM pg_class c
    WHERE c.relkind = 'v' AND c.relnamespace = 'public'::regnamespace
      AND obj_description(c.oid, 'pg_class') LIKE '%Autoría: Nadibeth Buiz%') AS vistas_modulo_c,
  (SELECT count(*) FROM pg_proc
    WHERE pronamespace = 'public'::regnamespace
      AND proname IN ('fn_nombre_actor', 'fn_con07_validar_credencial', 'fn_con07_experiencias_vigentes',
                      'fn_vac02_buscar_guias', 'fn_vac03_experiencias_sugeridas', 'fn_vac05_bandeja_funcionario'))
      AS funciones_consulta_c;