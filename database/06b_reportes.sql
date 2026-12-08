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
-- -- ---------------------------------------------------------------------------
-- REP-A-01 · Estado de conservación y operatividad de hitos por territorio y categoría
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_rep_a01_conservacion_hitos AS
SELECT h.NombreEstado    AS Estado,
       h.NombreMunicipio AS Municipio,
       h.NombreParroquia AS Parroquia,
       ch.NombreCategoria AS Categoria,
       COUNT(*)                                                                  AS TotalHitos,
       COUNT(*) FILTER (WHERE h.EstadoOperativo = 'disponible')                  AS Disponibles,
       COUNT(*) FILTER (WHERE h.EstadoOperativo = 'en restauración')             AS EnRestauracion,
       COUNT(*) FILTER (WHERE h.EstadoOperativo = 'clausurado temporalmente')    AS ClausuradosTemporalmente,
       COUNT(*) FILTER (WHERE h.EstadoOperativo = 'cerrado permanentemente')     AS CerradosPermanentemente,
       ROUND(100.0 * COUNT(*) FILTER (WHERE h.EstadoOperativo = 'disponible')
             / NULLIF(COUNT(*), 0), 1)                                           AS PorcentajeOperativo
  FROM hito h
  JOIN clasifica_hito ch
    ON (ch.EstadoHito, ch.MunicipioHito, ch.ParroquiaHito, ch.NombreHito)
     = (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito)
 GROUP BY 1, 2, 3, 4
 ORDER BY h.NombreEstado, h.NombreMunicipio, ch.NombreCategoria;
COMMENT ON VIEW v_rep_a01_conservacion_hitos
    IS 'REP-A-01 · Estado de conservación y operatividad de hitos por región y categoría · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- REP-A-02 · Ranking de hitos y rutas mejor y peor evaluados
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_rep_a02_ranking_evaluaciones AS
SELECT 'hito'::TEXT                                     AS TipoElemento,
       h.NombreEstado                                   AS Estado,
       h.NombreMunicipio                                AS Municipio,
       h.ParroquiaHito                                  AS Parroquia,
       h.NombreHito                                     AS NombreElemento,
       COUNT(e.CodigoEvaluacion)                        AS TotalEvaluaciones,
       ROUND(AVG(e.Calificacion), 2)                    AS CalificacionPromedio,
       ROUND(AVG(e.IndiceSeguridad), 2)                 AS SeguridadPromedio,
       MIN(e.Calificacion)                              AS CalificacionMinima,
       MAX(e.Calificacion)                              AS CalificacionMaxima
  FROM (SELECT NombreEstado, NombreMunicipio, NombreParroquia AS ParroquiaHito, NombreHito FROM hito) h
  LEFT JOIN evaluacion e
    ON (e.EstadoHito, e.MunicipioHito, e.ParroquiaHito, e.NombreHito)
     = (h.NombreEstado, h.NombreMunicipio, h.ParroquiaHito, h.NombreHito)
 GROUP BY 1, 2, 3, 4, 5
UNION ALL
SELECT 'ruta'::TEXT                                     AS TipoElemento,
       r.NombreEstado                                   AS Estado,
       r.NombreMunicipio                                AS Municipio,
       NULL::VARCHAR(80)                                AS Parroquia,
       r.NombreRuta                                     AS NombreElemento,
       COUNT(e.CodigoEvaluacion)                        AS TotalEvaluaciones,
       ROUND(AVG(e.Calificacion), 2)                    AS CalificacionPromedio,
       ROUND(AVG(e.IndiceSeguridad), 2)                 AS SeguridadPromedio,
       MIN(e.Calificacion)                              AS CalificacionMinima,
       MAX(e.Calificacion)                              AS CalificacionMaxima
  FROM ruta r
  LEFT JOIN evaluacion e
    ON (e.EstadoRuta, e.MunicipioRuta, e.NombreRuta)
     = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
 GROUP BY 1, 2, 3, 4, 5
 ORDER BY CalificacionPromedio DESC NULLS LAST, TotalEvaluaciones DESC, NombreElemento;
COMMENT ON VIEW v_rep_a02_ranking_evaluaciones
    IS 'REP-A-02 · Ranking de hitos y rutas mejor y peor evaluados · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- REP-A-03 · Afluencia de visitas registradas por hito, territorio y mes
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_rep_a03_afluencia_visitas AS
SELECT h.NombreEstado    AS Estado,
       h.NombreMunicipio AS Municipio,
       h.NombreParroquia AS Parroquia,
       h.NombreHito      AS Hito,
       h.EstadoOperativo,
       to_char(date_trunc('month', v.FechaHora), 'YYYY-MM') AS Mes,
       COUNT(v.FechaHora)                                    AS TotalVisitas,
       COUNT(DISTINCT v.TipoDocumento || '|' || v.NumeroDocumento) AS VisitantesUnicos
  FROM hito h
  LEFT JOIN visita v
    ON (v.EstadoHito, v.MunicipioHito, v.ParroquiaHito, v.NombreHito)
     = (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito)
 GROUP BY 1, 2, 3, 4, 5, 6
 ORDER BY TotalVisitas DESC, h.NombreEstado, h.NombreHito;
COMMENT ON VIEW v_rep_a03_afluencia_visitas
    IS 'REP-A-03 · Afluencia de visitas y visitantes únicos por hito y mes · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- REP-A-04 · Programación de eventos culturales por región y mes
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_rep_a04_eventos_region_mes AS
SELECT sc.EstadoHito    AS Estado,
       sc.MunicipioHito AS Municipio,
       to_char(date_trunc('month', ev.FechaHoraInicio), 'YYYY-MM') AS Mes,
       COUNT(DISTINCT ev.CodigoEvento)                             AS TotalEventos,
       COUNT(DISTINCT sc.NombreHito)                               AS HitosSedeInvolucrados,
       string_agg(DISTINCT ev.Nombre, '; ' ORDER BY ev.Nombre)     AS ListadoEventos
  FROM se_celebra_en sc
  JOIN evento ev ON ev.CodigoEvento = sc.CodigoEvento
 GROUP BY 1, 2, 3
 ORDER BY Mes DESC, sc.EstadoHito, sc.MunicipioHito;
COMMENT ON VIEW v_rep_a04_eventos_region_mes
    IS 'REP-A-04 · Eventos culturales y sedes involucradas por región y mes · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- REP-A-05 · Tasa de recorridos completados y abandonados por ruta
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_rep_a05_recorridos_rutas AS
SELECT r.NombreEstado    AS Estado,
       r.NombreMunicipio AS Municipio,
       r.NombreRuta,
       r.NivelDificultad,
       COUNT(rec.FechaHoraInicio)                                          AS TotalRecorridos,
       COUNT(*) FILTER (WHERE rec.Estatus = 'completado')                  AS Completados,
       COUNT(*) FILTER (WHERE rec.Estatus = 'abandonado')                  AS Abandonados,
       COUNT(*) FILTER (WHERE rec.Estatus = 'en curso')                    AS EnCurso,
       ROUND(100.0 * COUNT(*) FILTER (WHERE rec.Estatus = 'completado')
             / NULLIF(COUNT(rec.FechaHoraInicio), 0), 1)                   AS PorcentajeCompletados,
       ROUND(100.0 * COUNT(*) FILTER (WHERE rec.Estatus = 'abandonado')
             / NULLIF(COUNT(rec.FechaHoraInicio), 0), 1)                   AS PorcentajeAbandonados,
       ROUND((AVG(EXTRACT(EPOCH FROM (rec.FechaHoraFin - rec.FechaHoraInicio)) / 60.0)
              FILTER (WHERE rec.Estatus = 'completado'))::NUMERIC, 1)      AS DuracionRealPromedioMin
  FROM ruta r
  LEFT JOIN recorrido rec
    ON (rec.EstadoRuta, rec.MunicipioRuta, rec.NombreRuta)
     = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
 GROUP BY 1, 2, 3, 4
 ORDER BY TotalRecorridos DESC, r.NombreEstado, r.NombreRuta;
COMMENT ON VIEW v_rep_a05_recorridos_rutas
    IS 'REP-A-05 · Recorridos completados, abandonados y duración real promedio por ruta · Autoría: Stephany Trias';-- ############################################################################


-- ############################################################################
-- SECCIÓN B · Módulo B · Autoría: Aaron Rojas
-- Contenido:
--   REP-B-01 · v_rep_b01_incidencias_region    (M-47) · Incidencias y tiempos de resolución por región
--   REP-B-02 · v_rep_b02_transitabilidad_tramos (M-48) · Tramos con mayor frecuencia y duración de cierres
--   REP-B-03 · v_rep_b03_estado_paradas        (M-49) · Estado operacional de paradas y transbordos
--   REP-B-04 · v_rep_b04_demanda_rutas         (M-50) · Demanda y uso de rutas por categoría y dificultad
-- ############################################################################

-- ---------------------------------------------------------------------------
-- REP-B-01 · Monitoreo de incidencias y tiempos de resolución por región (M-47)
-- Reglas de derivación territorial:
--   · Si afecta HITO: región = (EstadoHito, MunicipioHito, ParroquiaHito).
--   · Si afecta TRAMO: región = municipios distintos de las rutas que lo transitan
--     (tramo ← transita ← ruta), con Parroquia = NULL. Si lo transitan rutas de
--     varios municipios, la incidencia cuenta una vez en cada municipio.
--   · Si ninguna ruta transita el tramo: Estado = 'Sin región', Municipio = 'Sin región'.
-- Criterios de tiempo promedio de resolución (solo incidencias resueltas):
--   · TiempoPromedioValidacionACierreHoras = AVG(FechaHoraCierre - FechaHoraValidacion).
--   · TiempoPromedioDeteccionACierreHoras  = AVG(FechaHoraCierre - FechaHoraDeteccion).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_rep_b01_incidencias_region AS
WITH incidencias_con_region AS (
    SELECT i.NumeroReporte,
           i.EstadoHito    AS Estado,
           i.MunicipioHito AS Municipio,
           i.ParroquiaHito AS Parroquia,
           'hito'::TEXT    AS TipoObjeto
      FROM incidencia i
     WHERE i.NombreHito IS NOT NULL
    UNION ALL
    SELECT i.NumeroReporte,
           COALESCE(rt.NombreEstado,    'Sin región')::VARCHAR(80) AS Estado,
           COALESCE(rt.NombreMunicipio, 'Sin región')::VARCHAR(80) AS Municipio,
           NULL::VARCHAR(80)                                       AS Parroquia,
           'tramo'::TEXT                                           AS TipoObjeto
      FROM incidencia i
      LEFT JOIN LATERAL (
          SELECT DISTINCT tr.NombreEstado, tr.NombreMunicipio
            FROM transita tr
           WHERE (tr.CodigoVia, tr.NumeroTramo) = (i.CodigoVia, i.NumeroTramo)
      ) rt ON TRUE
     WHERE i.CodigoVia IS NOT NULL
)
SELECT r.Estado,
       r.Municipio,
       r.Parroquia,
       to_char(date_trunc('month', i.FechaHoraDeteccion), 'YYYY-MM') AS Periodo,
       r.TipoObjeto,
       i.Estatus,
       COUNT(*)                                                 AS TotalIncidencias,
       COUNT(*) FILTER (WHERE i.Severidad = 'crítico')          AS Criticas,
       COUNT(*) FILTER (WHERE i.Severidad = 'medio')            AS Medias,
       COUNT(*) FILTER (WHERE i.Severidad = 'bajo')             AS Bajas,
       COALESCE(SUM(pr.TotalProrrogas), 0)::BIGINT              AS TotalProrrogas,
       COUNT(*) FILTER (WHERE pr.TotalProrrogas > 0)            AS IncidenciasConProrroga,
       ROUND((AVG(EXTRACT(EPOCH FROM (g.FechaHoraCierre - g.FechaHoraValidacion)) / 3600.0)
              FILTER (WHERE g.FechaHoraCierre IS NOT NULL))::NUMERIC, 2) AS TiempoPromedioValidacionACierreHoras,
       ROUND((AVG(EXTRACT(EPOCH FROM (g.FechaHoraCierre - i.FechaHoraDeteccion)) / 3600.0)
              FILTER (WHERE g.FechaHoraCierre IS NOT NULL))::NUMERIC, 2) AS TiempoPromedioDeteccionACierreHoras
  FROM incidencias_con_region r
  JOIN incidencia i ON i.NumeroReporte = r.NumeroReporte
  LEFT JOIN gestiona g ON g.NumeroReporte = i.NumeroReporte
  LEFT JOIN LATERAL (
      SELECT COUNT(*) AS TotalProrrogas
        FROM prorroga p
       WHERE p.NumeroReporte = i.NumeroReporte
  ) pr ON TRUE
 GROUP BY 1, 2, 3, 4, 5, 6
 ORDER BY r.Estado, r.Municipio, Periodo DESC, r.TipoObjeto, i.Estatus;
COMMENT ON VIEW v_rep_b01_incidencias_region
    IS 'REP-B-01 · Monitoreo de incidencias y tiempos de resolución por región · Autoría: Aaron Rojas';

-- ---------------------------------------------------------------------------
-- REP-B-02 · Transitabilidad y tramos con mayor frecuencia de cierre (M-48)
-- Regla de duración acumulada de cierres (solo incidencias validadas en GESTIONA):
--   · Resueltas: (FechaHoraCierre - FechaHoraValidacion).
--   · Activas:   (LOCALTIMESTAMP - FechaHoraValidacion).
-- Se acota con GREATEST(INTERVAL '0', ...) para evitar valores negativos.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_rep_b02_transitabilidad_tramos AS
SELECT t.CodigoVia,
       t.NombreVia,
       t.TipoVia,
       t.NumeroTramo,
       t.Longitud,
       t.Desnivel,
       t.Trazado,
       t.CondicionTerreno,
       t.EstadoOperativo,
       t.ModosPermitidos,
       inc.IncidenciasHistoricas,
       inc.IncidenciasValidadas,
       inc.IncidenciasPreliminares,
       inc.IncidenciasActivas,
       inc.IncidenciasResueltas,
       inc.IncidenciasCriticas,
       inc.DuracionAcumuladaCierresHoras,
       ROUND((inc.DuracionAcumuladaCierresHoras / 24.0)::NUMERIC, 2) AS DuracionAcumuladaCierresDias,
       rut.CantidadRutasAfectadas,
       rut.EstadosAfectados,
       rut.RutasAfectadas
  FROM v_tramo_con_desnivel t
  LEFT JOIN LATERAL (
      SELECT COUNT(*)                                                AS IncidenciasHistoricas,
             COUNT(*) FILTER (WHERE g.FechaHoraValidacion IS NOT NULL) AS IncidenciasValidadas,
             COUNT(*) FILTER (WHERE i.Estatus = 'preliminar')        AS IncidenciasPreliminares,
             COUNT(*) FILTER (WHERE i.Estatus = 'activo')            AS IncidenciasActivas,
             COUNT(*) FILTER (WHERE i.Estatus = 'resuelto')          AS IncidenciasResueltas,
             COUNT(*) FILTER (WHERE i.Severidad = 'crítico')         AS IncidenciasCriticas,
             ROUND((COALESCE(SUM(
                 EXTRACT(EPOCH FROM GREATEST(
                     INTERVAL '0',
                     CASE
                         WHEN g.FechaHoraCierre IS NOT NULL THEN g.FechaHoraCierre - g.FechaHoraValidacion
                         ELSE LOCALTIMESTAMP - g.FechaHoraValidacion
                     END
                 )) / 3600.0
             ) FILTER (WHERE g.FechaHoraValidacion IS NOT NULL), 0))::NUMERIC, 2) AS DuracionAcumuladaCierresHoras
        FROM incidencia i
        LEFT JOIN gestiona g ON g.NumeroReporte = i.NumeroReporte
       WHERE (i.CodigoVia, i.NumeroTramo) = (t.CodigoVia, t.NumeroTramo)
  ) inc ON TRUE
  LEFT JOIN LATERAL (
      SELECT COUNT(DISTINCT tr.NombreEstado || '|' || tr.NombreMunicipio || '|' || tr.NombreRuta) AS CantidadRutasAfectadas,
             string_agg(DISTINCT tr.NombreEstado, ', ' ORDER BY tr.NombreEstado)                   AS EstadosAfectados,
             string_agg(DISTINCT tr.NombreRuta,   '; ' ORDER BY tr.NombreRuta)                     AS RutasAfectadas
        FROM transita tr
       WHERE (tr.CodigoVia, tr.NumeroTramo) = (t.CodigoVia, t.NumeroTramo)
  ) rut ON TRUE
 ORDER BY inc.IncidenciasHistoricas DESC,
          inc.DuracionAcumuladaCierresHoras DESC,
          t.CodigoVia,
          t.NumeroTramo;
COMMENT ON VIEW v_rep_b02_transitabilidad_tramos
    IS 'REP-B-02 · Transitabilidad y tramos con mayor frecuencia y duración de cierres · Autoría: Aaron Rojas';

-- ---------------------------------------------------------------------------
-- REP-B-03 · Estado operacional de paradas y transbordos (M-49)
-- Muestra paradas fuera de servicio, en mantenimiento, con DisponibleTransbordo = FALSE
-- (por cierre total en tramo adyacente) o con vías adyacentes con cierre parcial
-- o incidencias activas, incluyendo modalidad, accesibilidad, equipamiento y tramos afectados.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_rep_b03_estado_paradas AS
WITH rutas_por_parada AS (
    SELECT rp.CodigoParada,
           COUNT(DISTINCT rp.ClaveRuta)                                    AS CantidadRutasVinculadas,
           string_agg(DISTINCT rp.NombreEstado, ', ' ORDER BY rp.NombreEstado) AS EstadosVinculados,
           string_agg(DISTINCT rp.NombreRuta,   '; ' ORDER BY rp.NombreRuta)   AS RutasVinculadas
      FROM (
          SELECT e.CodigoParada,
                 e.NombreEstado,
                 e.NombreRuta,
                 e.NombreEstado || '|' || e.NombreMunicipio || '|' || e.NombreRuta AS ClaveRuta
            FROM etapa e
           WHERE e.CodigoParada IS NOT NULL
          UNION
          SELECT a.CodigoParada,
                 tr.NombreEstado,
                 tr.NombreRuta,
                 tr.NombreEstado || '|' || tr.NombreMunicipio || '|' || tr.NombreRuta AS ClaveRuta
            FROM asociada_a a
            JOIN transita tr ON (tr.CodigoVia, tr.NumeroTramo) = (a.CodigoVia, a.NumeroTramo)
      ) rp
     GROUP BY rp.CodigoParada
)
SELECT p.CodigoParada,
       p.Nombre,
       p.Modalidad,
       p.TarifaBasica,
       p.NivelAccesibilidad,
       p.EstadoOperativo,
       p.DisponibleTransbordo,
       CASE
           WHEN p.EstadoOperativo <> 'activa' THEN 'parada ' || p.EstadoOperativo
           WHEN NOT p.DisponibleTransbordo    THEN 'tramo adyacente con cierre total'
           WHEN p.TramosCierreParcial > 0 OR p.TramosConIncidenciaActiva > 0
                                              THEN 'vía adyacente con cierre parcial o incidencia activa'
           ELSE 'operativa'
       END AS MotivoAfectacion,
       COALESCE(NULLIF(concat_ws(', ',
           CASE WHEN p.Techo           THEN 'Techo'           END,
           CASE WHEN p.Iluminacion     THEN 'Iluminación'     END,
           CASE WHEN p.Taquilla        THEN 'Taquilla'        END,
           CASE WHEN p.Vigilancia      THEN 'Vigilancia'      END,
           CASE WHEN p.Estacionamiento THEN 'Estacionamiento' END,
           CASE WHEN p.Bicicletero     THEN 'Bicicletero'     END
       ), ''), 'Sin equipamiento') AS Equipamiento,
       p.TotalTramosAsociados,
       p.TramosHabilitados,
       p.TramosCierreParcial,
       p.TramosCierreTotal,
       p.TramosConIncidenciaActiva,
       tr.TramosAfectados,
       tr.TodosTramosAsociados,
       COALESCE(rp.CantidadRutasVinculadas, 0)::BIGINT AS CantidadRutasVinculadas,
       rp.EstadosVinculados,
       rp.RutasVinculadas
  FROM v_parada_estado p
  LEFT JOIN rutas_por_parada rp ON rp.CodigoParada = p.CodigoParada
  LEFT JOIN LATERAL (
      SELECT string_agg(
                 v.Nombre || ' (T' || t.NumeroTramo || ': ' || t.EstadoOperativo || ')',
                 '; ' ORDER BY a.CodigoVia, a.NumeroTramo
             ) FILTER (WHERE t.EstadoOperativo <> 'habilitado' OR EXISTS (
                 SELECT 1
                   FROM incidencia i
                  WHERE (i.CodigoVia, i.NumeroTramo) = (t.CodigoVia, t.NumeroTramo)
                    AND i.Estatus = 'activo'
             )) AS TramosAfectados,
             string_agg(
                 v.Nombre || ' (T' || t.NumeroTramo || ': ' || t.EstadoOperativo || ')',
                 '; ' ORDER BY a.CodigoVia, a.NumeroTramo
             ) AS TodosTramosAsociados
        FROM asociada_a a
        JOIN tramo t ON (t.CodigoVia, t.NumeroTramo) = (a.CodigoVia, a.NumeroTramo)
        JOIN via v   ON v.CodigoVia = t.CodigoVia
       WHERE a.CodigoParada = p.CodigoParada
  ) tr ON TRUE
 WHERE p.EstadoOperativo <> 'activa'
    OR NOT p.DisponibleTransbordo
    OR p.TramosCierreParcial > 0
    OR p.TramosConIncidenciaActiva > 0
 ORDER BY p.DisponibleTransbordo ASC,
          (p.EstadoOperativo = 'fuera de servicio') DESC,
          (p.EstadoOperativo = 'en mantenimiento') DESC,
          p.CodigoParada;
COMMENT ON VIEW v_rep_b03_estado_paradas
    IS 'REP-B-03 · Estado operacional de paradas, transbordos y tramos adyacentes afectados · Autoría: Aaron Rojas';

-- ---------------------------------------------------------------------------
-- REP-B-04 · Demanda y uso de rutas por categoría y dificultad (M-50)
-- Una fila por (ruta, categoría) para permitir filtrado y agrupación directa por
-- categoría, estado, municipio, tipo de ruta y nivel de dificultad.
-- Combina v_ruta_resumen con recorridos (completados/totales) y evaluaciones.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_rep_b04_demanda_rutas AS
SELECT r.NombreEstado     AS Estado,
       r.NombreMunicipio  AS Municipio,
       cr.NombreCategoria AS Categoria,
       r.NombreRuta,
       CASE
           WHEN rf.NombreRuta IS NOT NULL THEN 'fija'::TEXT
           WHEN rd.NombreRuta IS NOT NULL THEN 'dinámica'::TEXT
           ELSE 'sin clasificar'::TEXT
       END                AS TipoRuta,
       r.NivelDificultad,
       r.MejorHorarioInicio,
       et.DuracionEstimada,
       dist.DistanciaTotalMetros,
       et.CostoBaseParadas,
       et.TotalEtapas,
       et.TotalHitos,
       et.TotalParadas,
       rec.RecorridosTotales,
       rec.RecorridosCompletados,
       rec.RecorridosEnCurso,
       rec.RecorridosAbandonados,
       ROUND(100.0 * rec.RecorridosCompletados / NULLIF(rec.RecorridosTotales, 0), 1) AS PorcentajeFinalizacion,
       ev.TotalEvaluaciones,
       ev.CalificacionPromedio,
       ev.SeguridadPromedio
  FROM ruta r
  LEFT JOIN ruta_fija rf
    ON (rf.NombreEstado, rf.NombreMunicipio, rf.NombreRuta)
     = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
  LEFT JOIN ruta_dinamica rd
    ON (rd.NombreEstado, rd.NombreMunicipio, rd.NombreRuta)
     = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
  JOIN clasifica_ruta cr
    ON (cr.EstadoRuta, cr.MunicipioRuta, cr.NombreRuta)
     = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
  LEFT JOIN LATERAL (
      SELECT COUNT(*)                                                         AS TotalEtapas,
             COUNT(*) FILTER (WHERE e.NombreHito IS NOT NULL)                 AS TotalHitos,
             COUNT(*) FILTER (WHERE e.CodigoParada IS NOT NULL)               AS TotalParadas,
             COALESCE(SUM(e.TiempoTraslado + e.TiempoPermanencia), 0)::BIGINT AS DuracionEstimada,
             COALESCE(SUM(p.TarifaBasica), 0)::NUMERIC(12,2)                  AS CostoBaseParadas
        FROM etapa e
        LEFT JOIN parada p ON p.CodigoParada = e.CodigoParada
       WHERE (e.NombreEstado, e.NombreMunicipio, e.NombreRuta)
           = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
  ) et ON TRUE
  LEFT JOIN LATERAL (
      SELECT COALESCE(SUM(t.Longitud), 0)::NUMERIC(12,2) AS DistanciaTotalMetros
        FROM transita tr
        JOIN tramo t ON (t.CodigoVia, t.NumeroTramo) = (tr.CodigoVia, tr.NumeroTramo)
       WHERE (tr.NombreEstado, tr.NombreMunicipio, tr.NombreRuta)
           = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
  ) dist ON TRUE
  LEFT JOIN LATERAL (
      SELECT COUNT(*)                                            AS RecorridosTotales,
             COUNT(*) FILTER (WHERE rc.Estatus = 'completado')   AS RecorridosCompletados,
             COUNT(*) FILTER (WHERE rc.Estatus = 'en curso')     AS RecorridosEnCurso,
             COUNT(*) FILTER (WHERE rc.Estatus = 'abandonado')   AS RecorridosAbandonados
        FROM recorrido rc
       WHERE (rc.EstadoRuta, rc.MunicipioRuta, rc.NombreRuta)
           = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
  ) rec ON TRUE
  LEFT JOIN LATERAL (
      SELECT COUNT(*)                       AS TotalEvaluaciones,
             ROUND(AVG(e.Calificacion), 2)    AS CalificacionPromedio,
             ROUND(AVG(e.IndiceSeguridad), 2) AS SeguridadPromedio
        FROM evaluacion e
       WHERE (e.EstadoRuta, e.MunicipioRuta, e.NombreRuta)
           = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
  ) ev ON TRUE
 ORDER BY rec.RecorridosCompletados DESC,
          ev.CalificacionPromedio DESC NULLS LAST,
          r.NombreEstado,
          r.NombreRuta,
          cr.NombreCategoria;
COMMENT ON VIEW v_rep_b04_demanda_rutas
    IS 'REP-B-04 · Demanda, finalización y valoración de rutas por categoría y dificultad · Autoría: Aaron Rojas';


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
