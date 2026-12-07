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
-- UTILIDADES COMPARTIDAS (se crean primero porque las usan varias secciones)
-- ############################################################################

-- ---------------------------------------------------------------------------
-- B.0 fn_distancia_haversine_m · Distancia geodésica en metros (SQL puro, sin PostGIS)
-- Radio medio terrestre R = 6.371.000 m. Acotado a [0, 1] antes de SQRT/ASIN
-- para evitar errores de punto flotante en puntos coincidentes o antipodales.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_distancia_haversine_m(
    p_lat1 DOUBLE PRECISION,
    p_lon1 DOUBLE PRECISION,
    p_lat2 DOUBLE PRECISION,
    p_lon2 DOUBLE PRECISION
)
RETURNS NUMERIC
LANGUAGE sql IMMUTABLE STRICT AS $$
    SELECT ROUND((
        2.0 * 6371000.0 * ASIN(
            SQRT(
                LEAST(1.0::DOUBLE PRECISION, GREATEST(0.0::DOUBLE PRECISION,
                    POWER(SIN(RADIANS(p_lat2 - p_lat1) / 2.0), 2.0)
                    + COS(RADIANS(p_lat1)) * COS(RADIANS(p_lat2))
                      * POWER(SIN(RADIANS(p_lon2 - p_lon1) / 2.0), 2.0)
                ))
            )
        )
    )::NUMERIC, 2);
$$;
COMMENT ON FUNCTION fn_distancia_haversine_m(DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION)
    IS 'Utilidad geográfica Haversine (metros) · Módulo B · Autoría: Aaron Rojas';


-- ############################################################################
-- SECCIÓN A · Módulo A · Autoría: Stephany Trias
-- ---------------------------------------------------------------------------
-- A.1 v_evaluacion_verificada · Vista de evaluaciones con RecorridoVerificado (RR-A-09, D-10)
-- Calcula el atributo derivado RecorridoVerificado: TRUE si el visitante completó la ruta
-- o registró una visita al hito en fecha anterior o igual a la emisión de la reseña.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_evaluacion_verificada AS
SELECT e.CodigoEvaluacion,
       e.Calificacion,
       e.IndiceSeguridad,
       e.FechaEmision,
       e.Opinion,
       e.TipoDocumento,
       e.NumeroDocumento,
       v.Nombres || ' ' || v.Apellidos AS NombreVisitante,
       CASE WHEN e.NombreRuta IS NOT NULL THEN 'ruta'::TEXT ELSE 'hito'::TEXT END AS TipoEvaluado,
       COALESCE(e.NombreRuta, e.NombreHito)::TEXT AS ObjetoEvaluado,
       e.EstadoRuta,
       e.MunicipioRuta,
       e.NombreRuta,
       e.EstadoHito,
       e.MunicipioHito,
       e.ParroquiaHito,
       e.NombreHito,
       CASE
           WHEN e.NombreRuta IS NOT NULL THEN EXISTS (
               SELECT 1 FROM recorrido r
                WHERE r.TipoDocumento = e.TipoDocumento
                  AND r.NumeroDocumento = e.NumeroDocumento
                  AND r.EstadoRuta = e.EstadoRuta
                  AND r.MunicipioRuta = e.MunicipioRuta
                  AND r.NombreRuta = e.NombreRuta
                  AND r.Estatus = 'completado'
                  AND r.FechaHoraFin::date <= e.FechaEmision
           )
           ELSE EXISTS (
               SELECT 1 FROM visita w
                WHERE w.TipoDocumento = e.TipoDocumento
                  AND w.NumeroDocumento = e.NumeroDocumento
                  AND w.EstadoHito = e.EstadoHito
                  AND w.MunicipioHito = e.MunicipioHito
                  AND w.ParroquiaHito = e.ParroquiaHito
                  AND w.NombreHito = e.NombreHito
                  AND w.FechaHora::date <= e.FechaEmision
           )
       END AS RecorridoVerificado
  FROM evaluacion e
  JOIN visitante v ON (v.TipoDocumento, v.NumeroDocumento) = (e.TipoDocumento, e.NumeroDocumento);
COMMENT ON VIEW v_evaluacion_verificada
    IS 'RR-A-09 / D-10 · Evaluaciones con atributo derivado RecorridoVerificado · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- A.2 CON-01 · Ficha integral de un hito y rutas (fijas o dinámicas) que lo incluyen
-- Devuelve datos espaciales, estado operativo, categorías, horarios, eventos activos
-- y las rutas donde el hito aparece como etapa.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_con01_ficha_hito(
    p_estado    TEXT,
    p_municipio TEXT,
    p_parroquia TEXT,
    p_hito      TEXT
)
RETURNS TABLE (
    NombreEstado         TEXT,
    NombreMunicipio      TEXT,
    NombreParroquia      TEXT,
    NombreHito           TEXT,
    Descripcion          TEXT,
    EstadoOperativo      TEXT,
    LibreAcceso          BOOLEAN,
    Latitud              NUMERIC,
    Longitud             NUMERIC,
    Elevacion            NUMERIC,
    AlturaEnEstructura   NUMERIC,
    Categorias           TEXT,
    HorariosVisita       TEXT,
    EventosProgramados   TEXT,
    CantidadAnclajesRA   BIGINT,
    RutasIncluidas       TEXT
)
LANGUAGE sql STABLE AS $$
    SELECT h.NombreEstado::TEXT,
           h.NombreMunicipio::TEXT,
           h.NombreParroquia::TEXT,
           h.NombreHito::TEXT,
           h.Descripcion,
           h.EstadoOperativo::TEXT,
           h.LibreAcceso,
           h.Latitud,
           h.Longitud,
           h.Elevacion,
           h.AlturaEnEstructura,
           (SELECT string_agg(ch.NombreCategoria, ', ' ORDER BY ch.NombreCategoria)
              FROM clasifica_hito ch
             WHERE (ch.EstadoHito, ch.MunicipioHito, ch.ParroquiaHito, ch.NombreHito)
                 = (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito)) AS Categorias,
           CASE
               WHEN h.LibreAcceso THEN 'Libre acceso (24 horas)'::TEXT
               ELSE (SELECT string_agg(hv.DiaSemana || ' ' || to_char(hv.HoraApertura, 'HH24:MI') || '-' || to_char(hv.HoraCierre, 'HH24:MI'), '; '
                            ORDER BY CASE hv.DiaSemana
                                WHEN 'lunes' THEN 1 WHEN 'martes' THEN 2 WHEN 'miércoles' THEN 3
                                WHEN 'jueves' THEN 4 WHEN 'viernes' THEN 5 WHEN 'sábado' THEN 6 ELSE 7 END)
                       FROM hito_horario_visita hv
                      WHERE (hv.NombreEstado, hv.NombreMunicipio, hv.NombreParroquia, hv.NombreHito)
                          = (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito))
           END AS HorariosVisita,
           (SELECT string_agg(ev.Nombre || ' (' || to_char(ev.FechaHoraInicio, 'DD/MM/YYYY') || ')', '; ' ORDER BY ev.FechaHoraInicio)
              FROM se_celebra_en sc
              JOIN evento ev ON ev.CodigoEvento = sc.CodigoEvento
             WHERE (sc.EstadoHito, sc.MunicipioHito, sc.ParroquiaHito, sc.NombreHito)
                 = (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito)) AS EventosProgramados,
           (SELECT COUNT(*)
              FROM anclaje_ra a
             WHERE (a.NombreEstado, a.NombreMunicipio, a.NombreParroquia, a.NombreHito)
                 = (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito)) AS CantidadAnclajesRA,
           (SELECT string_agg(DISTINCT r.NombreRuta || ' [' ||
                       CASE WHEN rf.NombreRuta IS NOT NULL THEN 'fija' ELSE 'dinámica' END ||
                       ', etapa ' || e.NumeroOrden || ']', '; ' ORDER BY r.NombreRuta || ' [' ||
                       CASE WHEN rf.NombreRuta IS NOT NULL THEN 'fija' ELSE 'dinámica' END ||
                       ', etapa ' || e.NumeroOrden || ']')
              FROM etapa e
              JOIN ruta r ON (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
                           = (e.NombreEstado, e.NombreMunicipio, e.NombreRuta)
              LEFT JOIN ruta_fija rf ON (rf.NombreEstado, rf.NombreMunicipio, rf.NombreRuta)
                                      = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
             WHERE (e.EstadoHito, e.MunicipioHito, e.ParroquiaHito, e.NombreHito)
                 = (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito)) AS RutasIncluidas
      FROM hito h
     WHERE LOWER(h.NombreEstado)    = LOWER(p_estado)
       AND LOWER(h.NombreMunicipio) = LOWER(p_municipio)
       AND LOWER(h.NombreParroquia) = LOWER(p_parroquia)
       AND LOWER(h.NombreHito)      = LOWER(p_hito);
$$;
COMMENT ON FUNCTION fn_con01_ficha_hito(TEXT, TEXT, TEXT, TEXT)
    IS 'CON-01 · Ficha integral de un hito y rutas fijas/dinámicas que lo incluyen · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- A.3 CON-04 · Valoraciones, seguridad y comentarios de visitantes sobre una ruta
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_con04_valoraciones_ruta(
    p_estado    TEXT,
    p_municipio TEXT,
    p_ruta      TEXT
)
RETURNS TABLE (
    CodigoEvaluacion    INTEGER,
    FechaEmision        DATE,
    Visitante           TEXT,
    PaisOrigen          TEXT,
    Calificacion        SMALLINT,
    IndiceSeguridad     SMALLINT,
    Opinion             TEXT,
    RecorridoVerificado BOOLEAN,
    PromedioRuta        NUMERIC,
    SeguridadRuta       NUMERIC
)
LANGUAGE sql STABLE AS $$
    SELECT ev.CodigoEvaluacion,
           ev.FechaEmision,
           ev.NombreVisitante::TEXT AS Visitante,
           v.PaisOrigen::TEXT,
           ev.Calificacion,
           ev.IndiceSeguridad,
           ev.Opinion,
           ev.RecorridoVerificado,
           ROUND(AVG(ev.Calificacion) OVER (), 2)    AS PromedioRuta,
           ROUND(AVG(ev.IndiceSeguridad) OVER (), 2) AS SeguridadRuta
      FROM v_evaluacion_verificada ev
      JOIN visitante v ON (v.TipoDocumento, v.NumeroDocumento) = (ev.TipoDocumento, ev.NumeroDocumento)
     WHERE LOWER(ev.EstadoRuta)    = LOWER(p_estado)
       AND LOWER(ev.MunicipioRuta) = LOWER(p_municipio)
       AND LOWER(ev.NombreRuta)    = LOWER(p_ruta)
     ORDER BY ev.FechaEmision DESC, ev.CodigoEvaluacion DESC;
$$;
COMMENT ON FUNCTION fn_con04_valoraciones_ruta(TEXT, TEXT, TEXT)
    IS 'CON-04 · Valoraciones, índice de seguridad y comentarios sobre una ruta · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- A.4 CON-05 · Recursos y modelos 3D de realidad aumentada cercanos a una ubicación
-- Calcula la distancia horizontal (Haversine) y la diferencia de elevación/altitud
-- respecto a la posición del dispositivo móvil, filtrando los que estén dentro de
-- su RadioActivacion (o el radio de búsqueda indicado).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_con05_recursos_ra_cercanos(
    p_latitud   DOUBLE PRECISION,
    p_longitud  DOUBLE PRECISION,
    p_elevacion NUMERIC DEFAULT 0,
    p_radio_m   NUMERIC DEFAULT 200
)
RETURNS TABLE (
    NombreHito            TEXT,
    EstadoOperativoHito   TEXT,
    NumeroAnclaje         INTEGER,
    IdRecurso3D           TEXT,
    DistanciaHorizontalM  NUMERIC,
    DiferenciaAltitudM    NUMERIC,
    RadioActivacionM      NUMERIC,
    Escala                NUMERIC,
    Azimut                NUMERIC,
    Inclinacion           NUMERIC,
    Rotacion              NUMERIC,
    DentroDeActivacion    BOOLEAN
)
LANGUAGE sql STABLE AS $$
    SELECT a.NombreHito::TEXT,
           h.EstadoOperativo::TEXT AS EstadoOperativoHito,
           a.NumeroAnclaje,
           a.IdRecurso3D::TEXT,
           fn_distancia_haversine_m(p_latitud, p_longitud, a.Latitud::DOUBLE PRECISION, a.Longitud::DOUBLE PRECISION) AS DistanciaHorizontalM,
           ABS((h.Elevacion + a.AltitudSuelo) - COALESCE(p_elevacion, 0)) AS DiferenciaAltitudM,
           a.RadioActivacion AS RadioActivacionM,
           a.Escala,
           a.Azimut,
           a.Inclinacion,
           a.Rotacion,
           (fn_distancia_haversine_m(p_latitud, p_longitud, a.Latitud::DOUBLE PRECISION, a.Longitud::DOUBLE PRECISION) <= a.RadioActivacion) AS DentroDeActivacion
      FROM anclaje_ra a
      JOIN hito h ON (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito)
                   = (a.NombreEstado, a.NombreMunicipio, a.NombreParroquia, a.NombreHito)
     WHERE fn_distancia_haversine_m(p_latitud, p_longitud, a.Latitud::DOUBLE PRECISION, a.Longitud::DOUBLE PRECISION) <= COALESCE(p_radio_m, 200)
     ORDER BY DistanciaHorizontalM ASC, a.NumeroAnclaje ASC;
$$;
COMMENT ON FUNCTION fn_con05_recursos_ra_cercanos(DOUBLE PRECISION, DOUBLE PRECISION, NUMERIC, NUMERIC)
    IS 'CON-05 · Recursos 3D de realidad aumentada cercanos a latitud, longitud y elevación · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- A.5 VA-A-02 · Consulta de agenda cultural y eventos próximos por territorio
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_vaa02_eventos_territorio(
    p_estado    TEXT DEFAULT NULL,
    p_municipio TEXT DEFAULT NULL
)
RETURNS TABLE (
    CodigoEvento    TEXT,
    NombreEvento    TEXT,
    Descripcion     TEXT,
    FechaHoraInicio TIMESTAMP,
    FechaHoraFin    TIMESTAMP,
    SedesHitos      TEXT,
    Municipios      TEXT,
    Estados         TEXT
)
LANGUAGE sql STABLE AS $$
    SELECT ev.CodigoEvento::TEXT,
           ev.Nombre::TEXT AS NombreEvento,
           ev.Descripcion,
           ev.FechaHoraInicio,
           ev.FechaHoraFin,
           string_agg(DISTINCT sc.NombreHito || ' (' || sc.ParroquiaHito || ')', '; ' ORDER BY sc.NombreHito || ' (' || sc.ParroquiaHito || ')') AS SedesHitos,
           string_agg(DISTINCT sc.MunicipioHito, ', ' ORDER BY sc.MunicipioHito) AS Municipios,
           string_agg(DISTINCT sc.EstadoHito, ', ' ORDER BY sc.EstadoHito) AS Estados
      FROM evento ev
      JOIN se_celebra_en sc ON sc.CodigoEvento = ev.CodigoEvento
     WHERE (p_estado IS NULL OR LOWER(sc.EstadoHito) = LOWER(p_estado))
       AND (p_municipio IS NULL OR LOWER(sc.MunicipioHito) = LOWER(p_municipio))
     GROUP BY ev.CodigoEvento, ev.Nombre, ev.Descripcion, ev.FechaHoraInicio, ev.FechaHoraFin
     ORDER BY ev.FechaHoraInicio ASC;
$$;
COMMENT ON FUNCTION fn_vaa02_eventos_territorio(TEXT, TEXT)
    IS 'VA-A-02 · Cartelera de eventos culturales por estado o municipio · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- A.6 VA-A-03 · Hitos disponibles por categoría y condición de libre acceso
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_vaa03_buscar_hitos_disponibles(
    p_categoria    TEXT DEFAULT NULL,
    p_estado       TEXT DEFAULT NULL,
    p_libre_acceso BOOLEAN DEFAULT NULL
)
RETURNS TABLE (
    NombreEstado    TEXT,
    NombreMunicipio TEXT,
    NombreParroquia TEXT,
    NombreHito      TEXT,
    Categorias      TEXT,
    LibreAcceso     BOOLEAN,
    Latitud         NUMERIC,
    Longitud        NUMERIC,
    Elevacion       NUMERIC
)
LANGUAGE sql STABLE AS $$
    SELECT h.NombreEstado::TEXT,
           h.NombreMunicipio::TEXT,
           h.NombreParroquia::TEXT,
           h.NombreHito::TEXT,
           string_agg(ch.NombreCategoria, ', ' ORDER BY ch.NombreCategoria) AS Categorias,
           h.LibreAcceso,
           h.Latitud,
           h.Longitud,
           h.Elevacion
      FROM hito h
      JOIN clasifica_hito ch
        ON (ch.EstadoHito, ch.MunicipioHito, ch.ParroquiaHito, ch.NombreHito)
         = (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito)
     WHERE h.EstadoOperativo = 'disponible'
       AND (p_estado IS NULL OR LOWER(h.NombreEstado) = LOWER(p_estado))
       AND (p_libre_acceso IS NULL OR h.LibreAcceso = p_libre_acceso)
       AND (p_categoria IS NULL OR EXISTS (
           SELECT 1 FROM clasifica_hito ch2
            WHERE (ch2.EstadoHito, ch2.MunicipioHito, ch2.ParroquiaHito, ch2.NombreHito)
                = (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito)
              AND LOWER(ch2.NombreCategoria) = LOWER(p_categoria)
       ))
     GROUP BY h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito,
              h.LibreAcceso, h.Latitud, h.Longitud, h.Elevacion
     ORDER BY h.NombreEstado, h.NombreMunicipio, h.NombreHito;
$$;
COMMENT ON FUNCTION fn_vaa03_buscar_hitos_disponibles(TEXT, TEXT, BOOLEAN)
    IS 'VA-A-03 · Búsqueda de hitos operativos por categoría, estado y libre acceso · Autoría: Stephany Trias';

-- ---------------------------------------------------------------------------
-- A.7 VA-A-04 · Historial de recorridos y visitas de un visitante
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_vaa04_historial_visitante(
    p_tipo_doc TEXT,
    p_num_doc  TEXT
)
RETURNS TABLE (
    TipoActividad   TEXT,
    FechaHoraInicio TIMESTAMP,
    FechaHoraFin    TIMESTAMP,
    LugarORuta      TEXT,
    Estado          TEXT,
    Municipio       TEXT,
    Estatus         TEXT
)
LANGUAGE sql STABLE AS $$
    SELECT 'recorrido de ruta'::TEXT AS TipoActividad,
           r.FechaHoraInicio,
           r.FechaHoraFin,
           r.NombreRuta::TEXT AS LugarORuta,
           r.EstadoRuta::TEXT AS Estado,
           r.MunicipioRuta::TEXT AS Municipio,
           r.Estatus::TEXT
      FROM recorrido r
     WHERE LOWER(r.TipoDocumento) = LOWER(p_tipo_doc)
       AND r.NumeroDocumento = p_num_doc
    UNION ALL
    SELECT 'visita a hito'::TEXT AS TipoActividad,
           v.FechaHora AS FechaHoraInicio,
           v.FechaHora AS FechaHoraFin,
           v.NombreHito::TEXT AS LugarORuta,
           v.EstadoHito::TEXT AS Estado,
           v.MunicipioHito::TEXT AS Municipio,
           'registrada'::TEXT AS Estatus
      FROM visita v
     WHERE LOWER(v.TipoDocumento) = LOWER(p_tipo_doc)
       AND v.NumeroDocumento = p_num_doc
     ORDER BY FechaHoraInicio DESC;
$$;
COMMENT ON FUNCTION fn_vaa04_historial_visitante(TEXT, TEXT)
    IS 'VA-A-04 · Bitácora cronológica de recorridos y visitas de un visitante · Autoría: Stephany Trias';
-- ############################################################################


-- ############################################################################
-- SECCIÓN B · Módulo B · Autoría: Aaron Rojas
-- Contenido:
--   B.0  fn_distancia_haversine_m          · Utilidad geográfica (Haversine en metros)
--   B.1  v_tramo_con_desnivel              · Atributo derivado Desnivel (RE-27, D-10)
--   B.2  v_parada_estado                   · Atributo derivado DisponibleTransbordo (RE-24, RR-B-14 b)
--   B.3  v_ruta_resumen                    · Atributo derivado DuracionEstimada y totales (RE-26, VA-B-02)
--   B.4  v_incidencia_detalle              · Ficha integral de incidencias, prórrogas y gestión (REQ-B-06..08)
--   B.5  fn_con02_rutas_por_categoria_territorio · CON-02: rutas por categoría y territorio
--   B.6  fn_con03_servicios_en_ruta        · CON-03: servicios cercanos a lo largo de una ruta
--   B.7  fn_con06_paradas_y_estado_vial_ruta · CON-06: paradas de la ruta y estado vial adyacente
--   B.8  fn_vab01_notificaciones_usuario / fn_vab01_marcar_notificacion_leida / fn_vab01_marcar_todas_leidas · VA-B-01
--   B.9  fn_vab02_calculadora_ruta         · VA-B-02: calculadora dinámica desglosada por etapa
--   B.10 fn_vab03_buscar_rutas_accesibles  · VA-B-03: búsqueda avanzada por accesibilidad y equipamiento
-- ############################################################################

-- (B.0 fn_distancia_haversine_m está al inicio del archivo, en «Utilidades compartidas»,
--  porque CON-05 de la Sección A también la usa y debe existir antes.)

-- ---------------------------------------------------------------------------
-- B.1 v_tramo_con_desnivel · Red vial con Desnivel derivado (RE-27, D-10, REQ-B-01)
-- Desnivel = nodo_fin.Elevacion - nodo_inicio.Elevacion (positivo = subida, negativo = bajada).
-- Incluye pendiente porcentual, modos permitidos agregados e incidencias activas.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_tramo_con_desnivel AS
SELECT t.CodigoVia,
       v.Nombre AS NombreVia,
       v.Tipo   AS TipoVia,
       t.NumeroTramo,
       t.Longitud,
       t.EstadoOperativo,
       t.Trazado,
       t.CondicionTerreno,
       t.CodigoNodoInicio,
       ni.Latitud   AS LatitudInicio,
       ni.Longitud  AS LongitudInicio,
       ni.Elevacion AS ElevacionInicio,
       t.CodigoNodoFin,
       nf.Latitud   AS LatitudFin,
       nf.Longitud  AS LongitudFin,
       nf.Elevacion AS ElevacionFin,
       (nf.Elevacion - ni.Elevacion) AS Desnivel,
       ROUND(((nf.Elevacion - ni.Elevacion) / NULLIF(t.Longitud, 0)) * 100.0, 2) AS PendientePorcentaje,
       (SELECT string_agg(m.ModoPermitido, ', ' ORDER BY m.ModoPermitido)
          FROM tramo_modo_permitido m
         WHERE (m.CodigoVia, m.NumeroTramo) = (t.CodigoVia, t.NumeroTramo)) AS ModosPermitidos,
       (SELECT COUNT(*)
          FROM incidencia i
         WHERE (i.CodigoVia, i.NumeroTramo) = (t.CodigoVia, t.NumeroTramo)
           AND i.Estatus = 'activo') AS IncidenciasActivas
FROM tramo t
JOIN via v        ON v.CodigoVia   = t.CodigoVia
JOIN nodo_vial ni ON ni.CodigoNodo = t.CodigoNodoInicio
JOIN nodo_vial nf ON nf.CodigoNodo = t.CodigoNodoFin;
COMMENT ON VIEW v_tramo_con_desnivel
    IS 'RE-27 / REQ-B-01 · Tramos con Desnivel derivado, modos e incidencias · Autoría: Aaron Rojas';

-- ---------------------------------------------------------------------------
-- B.2 v_parada_estado · Paradas con DisponibleTransbordo derivado (RE-24, RR-B-14 b, REQ-B-02)
-- DisponibleTransbordo = TRUE sii la parada está 'activa', posee tramos asociados
-- y NINGÚN tramo asociado está en 'cierre total'.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_parada_estado AS
SELECT p.CodigoParada,
       p.Nombre,
       p.Modalidad,
       p.TarifaBasica,
       p.NivelAccesibilidad,
       p.EstadoOperativo,
       p.FrecuenciaPromedio,
       p.AforoMaximo,
       p.Latitud,
       p.Longitud,
       p.Elevacion,
       p.HoraApertura,
       p.HoraCierre,
       p.Techo,
       p.Iluminacion,
       p.Taquilla,
       p.Vigilancia,
       p.Estacionamiento,
       p.Bicicletero,
       (p.EstadoOperativo = 'activa'
        AND tr.TotalTramosAsociados > 0
        AND tr.TramosCierreTotal = 0) AS DisponibleTransbordo,
       tr.TotalTramosAsociados,
       tr.TramosHabilitados,
       tr.TramosCierreParcial,
       tr.TramosCierreTotal,
       tr.TramosConIncidenciaActiva
FROM parada p
LEFT JOIN LATERAL (
    SELECT COUNT(*)                                                     AS TotalTramosAsociados,
           COUNT(*) FILTER (WHERE t.EstadoOperativo = 'habilitado')     AS TramosHabilitados,
           COUNT(*) FILTER (WHERE t.EstadoOperativo = 'cierre parcial') AS TramosCierreParcial,
           COUNT(*) FILTER (WHERE t.EstadoOperativo = 'cierre total')   AS TramosCierreTotal,
           COUNT(*) FILTER (WHERE EXISTS (
               SELECT 1
                 FROM incidencia i
                WHERE (i.CodigoVia, i.NumeroTramo) = (t.CodigoVia, t.NumeroTramo)
                  AND i.Estatus = 'activo'
           ))                                                           AS TramosConIncidenciaActiva
      FROM asociada_a a
      JOIN tramo t ON (t.CodigoVia, t.NumeroTramo) = (a.CodigoVia, a.NumeroTramo)
     WHERE a.CodigoParada = p.CodigoParada
) tr ON TRUE;
COMMENT ON VIEW v_parada_estado
    IS 'RE-24 / RR-B-14 b · Paradas con DisponibleTransbordo derivado y resumen vial · Autoría: Aaron Rojas';

-- ---------------------------------------------------------------------------
-- B.3 v_ruta_resumen · Rutas con DuracionEstimada derivada y métricas (RE-26, VA-B-02)
-- DuracionEstimada = SUM(TiempoTraslado + TiempoPermanencia) en minutos.
-- DistanciaTotalMetros = SUM(tramo.Longitud) en TRANSITA.
-- CostoBaseParadas = SUM(parada.TarifaBasica) de las etapas de parada.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_ruta_resumen AS
SELECT r.NombreEstado,
       r.NombreMunicipio,
       r.NombreRuta,
       r.MejorHorarioInicio,
       r.NivelDificultad,
       CASE
           WHEN rf.NombreRuta IS NOT NULL THEN 'fija'::TEXT
           WHEN rd.NombreRuta IS NOT NULL THEN 'dinámica'::TEXT
           ELSE 'sin clasificar'::TEXT
       END AS TipoRuta,
       rf.ExpertoCurador,
       rd.TipoDocumento   AS CreadorTipoDocumento,
       rd.NumeroDocumento AS CreadorNumeroDocumento,
       CASE WHEN vis.NumeroDocumento IS NOT NULL
            THEN vis.Nombres || ' ' || vis.Apellidos
       END AS CreadorNombre,
       COALESCE(rf.ExpertoCurador, vis.Nombres || ' ' || vis.Apellidos) AS CuradorOCreador,
       cat.Categorias,
       pref.PreferenciasTransporte,
       et.DuracionEstimada,
       dist.DistanciaTotalMetros,
       dist.DesnivelNetoMetros,
       et.CostoBaseParadas,
       et.TotalEtapas,
       et.TotalHitos,
       et.TotalParadas,
       dist.TotalTramosTransitados
FROM ruta r
LEFT JOIN ruta_fija rf
  ON (rf.NombreEstado, rf.NombreMunicipio, rf.NombreRuta)
   = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
LEFT JOIN ruta_dinamica rd
  ON (rd.NombreEstado, rd.NombreMunicipio, rd.NombreRuta)
   = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
LEFT JOIN visitante vis
  ON (vis.TipoDocumento, vis.NumeroDocumento) = (rd.TipoDocumento, rd.NumeroDocumento)
LEFT JOIN LATERAL (
    SELECT COUNT(*)                                                                  AS TotalEtapas,
           COUNT(*) FILTER (WHERE e.NombreHito IS NOT NULL)                          AS TotalHitos,
           COUNT(*) FILTER (WHERE e.CodigoParada IS NOT NULL)                        AS TotalParadas,
           COALESCE(SUM(e.TiempoTraslado + e.TiempoPermanencia), 0)::BIGINT          AS DuracionEstimada,
           COALESCE(SUM(p.TarifaBasica), 0)::NUMERIC(12,2)                           AS CostoBaseParadas
      FROM etapa e
      LEFT JOIN parada p ON p.CodigoParada = e.CodigoParada
     WHERE (e.NombreEstado, e.NombreMunicipio, e.NombreRuta)
         = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
) et ON TRUE
LEFT JOIN LATERAL (
    SELECT COUNT(*)                                                                  AS TotalTramosTransitados,
           COALESCE(SUM(t.Longitud), 0)::NUMERIC(12,2)                               AS DistanciaTotalMetros,
           COALESCE(SUM(nf.Elevacion - ni.Elevacion), 0)::NUMERIC(10,2)              AS DesnivelNetoMetros
      FROM transita tr
      JOIN tramo t      ON (t.CodigoVia, t.NumeroTramo) = (tr.CodigoVia, tr.NumeroTramo)
      JOIN nodo_vial ni ON ni.CodigoNodo = t.CodigoNodoInicio
      JOIN nodo_vial nf ON nf.CodigoNodo = t.CodigoNodoFin
     WHERE (tr.NombreEstado, tr.NombreMunicipio, tr.NombreRuta)
         = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
) dist ON TRUE
LEFT JOIN LATERAL (
    SELECT string_agg(cr.NombreCategoria, ', ' ORDER BY cr.NombreCategoria) AS Categorias
      FROM clasifica_ruta cr
     WHERE (cr.EstadoRuta, cr.MunicipioRuta, cr.NombreRuta)
         = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
) cat ON TRUE
LEFT JOIN LATERAL (
    SELECT string_agg(rp.PreferenciaTransporte, ', ' ORDER BY rp.PreferenciaTransporte) AS PreferenciasTransporte
      FROM ruta_dinamica_preferencia rp
     WHERE (rp.NombreEstado, rp.NombreMunicipio, rp.NombreRuta)
         = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
) pref ON TRUE;
COMMENT ON VIEW v_ruta_resumen
    IS 'RE-26 / VA-B-02 · Resumen de rutas con DuracionEstimada, distancia y costo base · Autoría: Aaron Rojas';

-- ---------------------------------------------------------------------------
-- B.4 v_incidencia_detalle · Ficha de incidencias con fecha vigente, prórrogas y gestión
-- (REQ-B-06, REQ-B-07, REQ-B-08, RE-17, RE-18). Independiente de la Sección C.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_incidencia_detalle AS
SELECT i.NumeroReporte,
       i.FechaHoraDeteccion,
       i.FechaEstimadaResolucion,
       GREATEST(i.FechaEstimadaResolucion, COALESCE(pr.UltimaProrroga, i.FechaEstimadaResolucion)) AS FechaResolucionVigente,
       pr.TotalProrrogas AS CantidadProrrogas,
       i.Narrativa,
       i.Estatus,
       i.Severidad,
       CASE WHEN i.NombreHito IS NOT NULL THEN 'hito'::TEXT ELSE 'tramo'::TEXT END AS TipoObjeto,
       COALESCE(i.NombreHito, v.Nombre || ' (Tramo ' || i.NumeroTramo || ')')::TEXT AS ObjetoAfectado,
       i.EstadoHito,
       i.MunicipioHito,
       i.ParroquiaHito,
       i.NombreHito,
       i.CodigoVia,
       v.Nombre AS NombreVia,
       i.NumeroTramo,
       i.IdUsuarioReporta,
       fn_tipo_actor(i.IdUsuarioReporta) AS TipoReportante,
       COALESCE(
           vr.Nombres || ' ' || vr.Apellidos,
           gr.Nombres || ' ' || gr.Apellidos,
           fr.Nombres || ' ' || fr.Apellidos
       ) AS NombreReportante,
       g.CedulaFuncionario,
       CASE WHEN fg.CedulaFuncionario IS NOT NULL
            THEN fg.Nombres || ' ' || fg.Apellidos
       END AS NombreGestor,
       g.FechaHoraValidacion,
       g.FechaHoraCierre
FROM incidencia i
LEFT JOIN via v           ON v.CodigoVia          = i.CodigoVia
LEFT JOIN visitante vr    ON vr.IdUsuario         = i.IdUsuarioReporta
LEFT JOIN guia gr         ON gr.IdUsuario         = i.IdUsuarioReporta
LEFT JOIN funcionario fr  ON fr.IdUsuario         = i.IdUsuarioReporta
LEFT JOIN gestiona g      ON g.NumeroReporte      = i.NumeroReporte
LEFT JOIN funcionario fg  ON fg.CedulaFuncionario = g.CedulaFuncionario
LEFT JOIN LATERAL (
    SELECT COUNT(*)                     AS TotalProrrogas,
           MAX(p.NuevaFechaResolucion)  AS UltimaProrroga
      FROM prorroga p
     WHERE p.NumeroReporte = i.NumeroReporte
) pr ON TRUE;
COMMENT ON VIEW v_incidencia_detalle
    IS 'REQ-B-06..08 · Incidencias con prórrogas, fecha vigente, reportante y gestor · Autoría: Aaron Rojas';

-- ---------------------------------------------------------------------------
-- B.5 CON-02 · Rutas de una categoría dada en un estado o municipio
-- Filtra por categoría (obligatoria, sin distinguir mayúsculas) y opcionalmente
-- por estado y/o municipio, mostrando tipo (fija/dinámica) y DuracionEstimada.
-- Uso: SELECT * FROM fn_con02_rutas_por_categoria_territorio('Patrimonio religioso', 'Distrito Capital');
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_con02_rutas_por_categoria_territorio(
    p_categoria TEXT,
    p_estado    TEXT DEFAULT NULL,
    p_municipio TEXT DEFAULT NULL
)
RETURNS TABLE (
    NombreEstado         TEXT,
    NombreMunicipio      TEXT,
    NombreRuta           TEXT,
    TipoRuta             TEXT,
    NivelDificultad      TEXT,
    MejorHorarioInicio   TIME,
    DuracionEstimada     BIGINT,
    DistanciaTotalMetros NUMERIC,
    CostoBaseParadas     NUMERIC,
    TotalEtapas          BIGINT,
    Categorias           TEXT,
    CuradorOCreador      TEXT
)
LANGUAGE sql STABLE AS $$
    SELECT r.NombreEstado::TEXT,
           r.NombreMunicipio::TEXT,
           r.NombreRuta::TEXT,
           r.TipoRuta,
           r.NivelDificultad::TEXT,
           r.MejorHorarioInicio,
           r.DuracionEstimada,
           r.DistanciaTotalMetros,
           r.CostoBaseParadas,
           r.TotalEtapas,
           r.Categorias,
           r.CuradorOCreador::TEXT
      FROM v_ruta_resumen r
      JOIN clasifica_ruta cr
        ON (cr.EstadoRuta, cr.MunicipioRuta, cr.NombreRuta)
         = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
     WHERE LOWER(cr.NombreCategoria) = LOWER(p_categoria)
       AND (p_estado    IS NULL OR LOWER(r.NombreEstado)    = LOWER(p_estado))
       AND (p_municipio IS NULL OR LOWER(r.NombreMunicipio) = LOWER(p_municipio))
     ORDER BY r.NombreEstado, r.NombreMunicipio, r.DuracionEstimada, r.NombreRuta;
$$;
COMMENT ON FUNCTION fn_con02_rutas_por_categoria_territorio(TEXT, TEXT, TEXT)
    IS 'CON-02 · Rutas por categoría y territorio (estado/municipio) · Autoría: Aaron Rojas';

-- ---------------------------------------------------------------------------
-- B.6 CON-03 · Servicios de una tipología disponibles a lo largo de una ruta
-- Busca servicios cuya distancia Haversine a alguna etapa (hito o parada) de la
-- ruta sea <= p_radio_m (por defecto 500 m), a partir de p_etapa_actual.
-- Devuelve cada servicio una sola vez asociado a su etapa más cercana, con datos
-- del oferente y tiempo estimado de llegada y acumulado en la ruta.
-- Uso: SELECT * FROM fn_con03_servicios_en_ruta('Distrito Capital','Libertador','Ruta del Libertador en el Centro Histórico','alimentación');
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_con03_servicios_en_ruta(
    p_estado       TEXT,
    p_municipio    TEXT,
    p_ruta         TEXT,
    p_tipologia    TEXT    DEFAULT NULL,
    p_radio_m      NUMERIC DEFAULT 500,
    p_etapa_actual INTEGER DEFAULT 1
)
RETURNS TABLE (
    CodigoServicio         TEXT,
    NombreServicio         TEXT,
    Tipologia              TEXT,
    Descripcion            TEXT,
    Precio                 NUMERIC,
    TipoOferente           TEXT,
    IdentificadorOferente  TEXT,
    Oferente               TEXT,
    EtapaMasCercana        INTEGER,
    TipoEtapa              TEXT,
    PuntoReferencia        TEXT,
    DistanciaMetros        NUMERIC,
    TiempoLlegadaMin       BIGINT,
    TiempoAcumuladoRutaMin BIGINT
)
LANGUAGE sql STABLE AS $$
    WITH etapas_ruta AS (
        SELECT e.NumeroOrden,
               e.TiempoTraslado,
               e.TiempoPermanencia,
               CASE WHEN e.NombreHito IS NOT NULL THEN 'hito'::TEXT ELSE 'parada'::TEXT END AS TipoEtapa,
               COALESCE(e.NombreHito, p.Nombre)::TEXT AS PuntoReferencia,
               COALESCE(h.Latitud, p.Latitud)         AS Latitud,
               COALESCE(h.Longitud, p.Longitud)       AS Longitud,
               SUM(e.TiempoTraslado + e.TiempoPermanencia) OVER (ORDER BY e.NumeroOrden) AS TiempoAcumuladoRutaMin
          FROM etapa e
          LEFT JOIN hito h
            ON (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito)
             = (e.EstadoHito, e.MunicipioHito, e.ParroquiaHito, e.NombreHito)
          LEFT JOIN parada p ON p.CodigoParada = e.CodigoParada
         WHERE e.NombreEstado    = p_estado
           AND e.NombreMunicipio = p_municipio
           AND e.NombreRuta      = p_ruta
    ),
    etapas_con_llegada AS (
        SELECT er.*,
               CASE
                   WHEN er.NumeroOrden = GREATEST(COALESCE(p_etapa_actual, 1), 1) THEN 0::BIGINT
                   ELSE COALESCE((
                       SELECT SUM(
                           CASE
                               WHEN er2.NumeroOrden = GREATEST(COALESCE(p_etapa_actual, 1), 1) THEN er2.TiempoPermanencia
                               WHEN er2.NumeroOrden < er.NumeroOrden THEN er2.TiempoTraslado + er2.TiempoPermanencia
                               ELSE er2.TiempoTraslado
                           END
                       )::BIGINT
                         FROM etapas_ruta er2
                        WHERE er2.NumeroOrden BETWEEN GREATEST(COALESCE(p_etapa_actual, 1), 1) AND er.NumeroOrden
                   ), 0::BIGINT)
               END AS TiempoLlegadaMin
          FROM etapas_ruta er
         WHERE er.NumeroOrden >= GREATEST(COALESCE(p_etapa_actual, 1), 1)
    ),
    cercanos AS (
        SELECT DISTINCT ON (s.CodigoServicio)
               s.CodigoServicio::TEXT AS CodigoServicio,
               s.NombreServicio::TEXT AS NombreServicio,
               s.Tipologia::TEXT      AS Tipologia,
               s.Descripcion          AS Descripcion,
               s.Precio               AS Precio,
               fn_tipo_actor(s.IdUsuarioOferente) AS TipoOferente,
               COALESCE(co.RIFComercio, g.NumeroRTN || ' / ' || g.CodigoLicencia, inst.RIFInstitucion)::TEXT AS IdentificadorOferente,
               COALESCE(co.RazonSocial, g.Nombres || ' ' || g.Apellidos, inst.DenominacionOficial)::TEXT AS Oferente,
               el.NumeroOrden         AS EtapaMasCercana,
               el.TipoEtapa           AS TipoEtapa,
               el.PuntoReferencia     AS PuntoReferencia,
               fn_distancia_haversine_m(el.Latitud, el.Longitud, s.Latitud, s.Longitud) AS DistanciaMetros,
               el.TiempoLlegadaMin    AS TiempoLlegadaMin,
               el.TiempoAcumuladoRutaMin AS TiempoAcumuladoRutaMin
          FROM servicio s
          JOIN etapas_con_llegada el
            ON fn_distancia_haversine_m(el.Latitud, el.Longitud, s.Latitud, s.Longitud) <= COALESCE(p_radio_m, 500)
          LEFT JOIN comercio co      ON co.IdUsuario   = s.IdUsuarioOferente
          LEFT JOIN guia g           ON g.IdUsuario    = s.IdUsuarioOferente
          LEFT JOIN institucion inst ON inst.IdUsuario = s.IdUsuarioOferente
         WHERE (p_tipologia IS NULL OR LOWER(s.Tipologia) = LOWER(p_tipologia))
         ORDER BY s.CodigoServicio,
                  fn_distancia_haversine_m(el.Latitud, el.Longitud, s.Latitud, s.Longitud) ASC,
                  el.NumeroOrden ASC
    )
    SELECT CodigoServicio,
           NombreServicio,
           Tipologia,
           Descripcion,
           Precio,
           TipoOferente,
           IdentificadorOferente,
           Oferente,
           EtapaMasCercana,
           TipoEtapa,
           PuntoReferencia,
           DistanciaMetros,
           TiempoLlegadaMin,
           TiempoAcumuladoRutaMin
      FROM cercanos
     ORDER BY EtapaMasCercana ASC, DistanciaMetros ASC, Precio ASC, CodigoServicio ASC;
$$;
COMMENT ON FUNCTION fn_con03_servicios_en_ruta(TEXT, TEXT, TEXT, TEXT, NUMERIC, INTEGER)
    IS 'CON-03 · Servicios cercanos (Haversine) a lo largo de una ruta con tiempo estimado · Autoría: Aaron Rojas';

-- ---------------------------------------------------------------------------
-- B.7 CON-06 · Paradas a lo largo de una ruta y estado operativo de sus vías adyacentes
-- Incluye paradas que son etapas directas de la ruta y, si p_incluir_adyacentes = TRUE,
-- también las vinculadas a tramos transitados (ASOCIADA_A) o cercanas a hitos (CERCANA_A).
-- Para cada parada y cada tramo adyacente reporta EstadoOperativo, incidencias activas,
-- DisponibleTransbordo y si sus vías están operativas y sin incidencias.
-- Uso: SELECT * FROM fn_con06_paradas_y_estado_vial_ruta('Distrito Capital','Libertador','Caracas en Metro: del Panteón a San José');
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_con06_paradas_y_estado_vial_ruta(
    p_estado             TEXT,
    p_municipio          TEXT,
    p_ruta               TEXT,
    p_incluir_adyacentes BOOLEAN DEFAULT TRUE
)
RETURNS TABLE (
    OrdenEtapa                   INTEGER,
    VinculoRuta                  TEXT,
    CodigoParada                 TEXT,
    NombreParada                 TEXT,
    Modalidad                    TEXT,
    EstadoOperativoParada        TEXT,
    DisponibleTransbordo         BOOLEAN,
    NivelAccesibilidad           TEXT,
    TarifaBasica                 NUMERIC,
    CodigoVia                    TEXT,
    NombreVia                    TEXT,
    NumeroTramo                  INTEGER,
    EstadoOperativoTramo         TEXT,
    IncidenciasActivasTramo      BIGINT,
    DetalleIncidenciasActivas    TEXT,
    TramoOperativoSinIncidencias BOOLEAN,
    TodasViasParadaOperativas    BOOLEAN
)
LANGUAGE sql STABLE AS $$
    WITH paradas_ruta AS (
        -- 1) Paradas que son etapas directas de la ruta
        SELECT e.CodigoParada,
               e.NumeroOrden AS OrdenEtapa,
               1             AS Prioridad,
               'etapa de la ruta'::TEXT AS VinculoRuta
          FROM etapa e
         WHERE e.NombreEstado    = p_estado
           AND e.NombreMunicipio = p_municipio
           AND e.NombreRuta      = p_ruta
           AND e.CodigoParada IS NOT NULL
        UNION ALL
        -- 2) Paradas asociadas a tramos transitados por la ruta
        SELECT a.CodigoParada,
               tr.NumeroOrden AS OrdenEtapa,
               2              AS Prioridad,
               'tramo transitado'::TEXT AS VinculoRuta
          FROM transita tr
          JOIN asociada_a a ON (a.CodigoVia, a.NumeroTramo) = (tr.CodigoVia, tr.NumeroTramo)
         WHERE COALESCE(p_incluir_adyacentes, TRUE)
           AND tr.NombreEstado    = p_estado
           AND tr.NombreMunicipio = p_municipio
           AND tr.NombreRuta      = p_ruta
        UNION ALL
        -- 3) Paradas cercanas a hitos de la ruta
        SELECT c.CodigoParada,
               e.NumeroOrden AS OrdenEtapa,
               3             AS Prioridad,
               'cercana a hito'::TEXT AS VinculoRuta
          FROM etapa e
          JOIN cercana_a c
            ON (c.EstadoHito, c.MunicipioHito, c.ParroquiaHito, c.NombreHito)
             = (e.EstadoHito, e.MunicipioHito, e.ParroquiaHito, e.NombreHito)
         WHERE COALESCE(p_incluir_adyacentes, TRUE)
           AND e.NombreEstado    = p_estado
           AND e.NombreMunicipio = p_municipio
           AND e.NombreRuta      = p_ruta
           AND e.NombreHito IS NOT NULL
    ),
    paradas_unicas AS (
        SELECT DISTINCT ON (pr.CodigoParada)
               pr.CodigoParada,
               pr.OrdenEtapa,
               pr.VinculoRuta
          FROM paradas_ruta pr
         ORDER BY pr.CodigoParada, pr.Prioridad ASC, pr.OrdenEtapa ASC
    )
    SELECT pu.OrdenEtapa,
           pu.VinculoRuta,
           pe.CodigoParada::TEXT,
           pe.Nombre::TEXT,
           pe.Modalidad::TEXT,
           pe.EstadoOperativo::TEXT,
           pe.DisponibleTransbordo,
           pe.NivelAccesibilidad::TEXT,
           pe.TarifaBasica,
           a.CodigoVia::TEXT,
           v.Nombre::TEXT,
           a.NumeroTramo,
           t.EstadoOperativo::TEXT,
           COALESCE(inc.TotalActivas, 0)::BIGINT,
           inc.DetalleActivas,
           (COALESCE(t.EstadoOperativo = 'habilitado', FALSE) AND COALESCE(inc.TotalActivas, 0) = 0) AS TramoOperativoSinIncidencias,
           (pe.DisponibleTransbordo AND pe.TramosCierreParcial = 0 AND pe.TramosConIncidenciaActiva = 0) AS TodasViasParadaOperativas
      FROM paradas_unicas pu
      JOIN v_parada_estado pe ON pe.CodigoParada = pu.CodigoParada
      LEFT JOIN asociada_a a  ON a.CodigoParada  = pe.CodigoParada
      LEFT JOIN tramo t       ON (t.CodigoVia, t.NumeroTramo) = (a.CodigoVia, a.NumeroTramo)
      LEFT JOIN via v         ON v.CodigoVia     = a.CodigoVia
      LEFT JOIN LATERAL (
          SELECT COUNT(*) AS TotalActivas,
                 string_agg('#' || i.NumeroReporte || ' [' || i.Severidad || '] ' || i.Narrativa,
                            ' | ' ORDER BY i.FechaHoraDeteccion) AS DetalleActivas
            FROM incidencia i
           WHERE (i.CodigoVia, i.NumeroTramo) = (t.CodigoVia, t.NumeroTramo)
             AND i.Estatus = 'activo'
      ) inc ON TRUE
     ORDER BY pu.OrdenEtapa ASC, pe.CodigoParada ASC, a.CodigoVia ASC, a.NumeroTramo ASC;
$$;
COMMENT ON FUNCTION fn_con06_paradas_y_estado_vial_ruta(TEXT, TEXT, TEXT, BOOLEAN)
    IS 'CON-06 · Paradas a lo largo de una ruta y transitabilidad de vías adyacentes · Autoría: Aaron Rojas';

-- ---------------------------------------------------------------------------
-- B.8 VA-B-01 · Centro de notificaciones por usuario (M-45)
-- Listar alertas (no leídas primero) y marcar una o todas como leídas.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_vab01_notificaciones_usuario(
    p_idusuario      INTEGER,
    p_solo_no_leidas BOOLEAN DEFAULT FALSE
)
RETURNS TABLE (
    IdNotificacion   INTEGER,
    Titulo           TEXT,
    Mensaje          TEXT,
    FechaHoraEmision TIMESTAMP,
    TipoNotificacion TEXT,
    EstatusLectura   TEXT
)
LANGUAGE sql STABLE AS $$
    SELECT n.IdNotificacion,
           n.Titulo::TEXT,
           n.Mensaje,
           n.FechaHoraEmision,
           n.TipoNotificacion::TEXT,
           n.EstatusLectura::TEXT
      FROM notificacion n
     WHERE n.IdUsuario = p_idusuario
       AND (NOT COALESCE(p_solo_no_leidas, FALSE) OR n.EstatusLectura = 'no leído')
     ORDER BY (n.EstatusLectura = 'no leído') DESC,
              n.FechaHoraEmision DESC,
              n.IdNotificacion DESC;
$$;
COMMENT ON FUNCTION fn_vab01_notificaciones_usuario(INTEGER, BOOLEAN)
    IS 'VA-B-01 · Bandeja de notificaciones de un usuario · Autoría: Aaron Rojas';

CREATE OR REPLACE FUNCTION fn_vab01_marcar_notificacion_leida(
    p_idnotificacion INTEGER,
    p_idusuario      INTEGER
)
RETURNS BOOLEAN
LANGUAGE plpgsql VOLATILE AS $$
BEGIN
    UPDATE notificacion
       SET EstatusLectura = 'leído'
     WHERE IdNotificacion = p_idnotificacion
       AND IdUsuario      = p_idusuario;
    RETURN FOUND;
END;
$$;
COMMENT ON FUNCTION fn_vab01_marcar_notificacion_leida(INTEGER, INTEGER)
    IS 'VA-B-01 · Marca como leída una notificación verificando propietario · Autoría: Aaron Rojas';

CREATE OR REPLACE FUNCTION fn_vab01_marcar_todas_leidas(p_idusuario INTEGER)
RETURNS INTEGER
LANGUAGE plpgsql VOLATILE AS $$
DECLARE
    v_total INTEGER;
BEGIN
    UPDATE notificacion
       SET EstatusLectura = 'leído'
     WHERE IdUsuario      = p_idusuario
       AND EstatusLectura = 'no leído';
    GET DIAGNOSTICS v_total = ROW_COUNT;
    RETURN v_total;
END;
$$;
COMMENT ON FUNCTION fn_vab01_marcar_todas_leidas(INTEGER)
    IS 'VA-B-01 · Marca como leídas todas las notificaciones pendientes de un usuario · Autoría: Aaron Rojas';

-- ---------------------------------------------------------------------------
-- B.9 VA-B-02 · Calculadora dinámica de ruta (M-41, M-42)
-- Desglosa por etapa el tiempo (traslado, permanencia y acumulado), la distancia
-- (tramos de TRANSITA y acumulada), el desnivel y el costo base de paradas.
-- Uso: SELECT * FROM fn_vab02_calculadora_ruta('Distrito Capital','Libertador','Caracas en Metro: del Panteón a San José');
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_vab02_calculadora_ruta(
    p_estado    TEXT,
    p_municipio TEXT,
    p_ruta      TEXT
)
RETURNS TABLE (
    NumeroOrden             INTEGER,
    TipoEtapa               TEXT,
    NombrePunto             TEXT,
    ModalidadParada         TEXT,
    TiempoTrasladoMin       INTEGER,
    TiempoPermanenciaMin    INTEGER,
    TiempoEtapaMin          INTEGER,
    TiempoAcumuladoMin      BIGINT,
    DistanciaEtapaMetros    NUMERIC,
    DistanciaAcumuladaMetros NUMERIC,
    DesnivelEtapaMetros     NUMERIC,
    CostoEtapa              NUMERIC,
    CostoAcumulado          NUMERIC,
    TramosRecorridos        TEXT
)
LANGUAGE sql STABLE AS $$
    SELECT e.NumeroOrden,
           CASE WHEN e.NombreHito IS NOT NULL THEN 'hito'::TEXT ELSE 'parada'::TEXT END AS TipoEtapa,
           COALESCE(e.NombreHito, p.Nombre)::TEXT AS NombrePunto,
           p.Modalidad::TEXT AS ModalidadParada,
           e.TiempoTraslado,
           e.TiempoPermanencia,
           (e.TiempoTraslado + e.TiempoPermanencia) AS TiempoEtapaMin,
           SUM(e.TiempoTraslado + e.TiempoPermanencia) OVER (ORDER BY e.NumeroOrden) AS TiempoAcumuladoMin,
           tr.DistanciaEtapaMetros,
           SUM(tr.DistanciaEtapaMetros) OVER (ORDER BY e.NumeroOrden) AS DistanciaAcumuladaMetros,
           tr.DesnivelEtapaMetros,
           COALESCE(p.TarifaBasica, 0)::NUMERIC(10,2) AS CostoEtapa,
           SUM(COALESCE(p.TarifaBasica, 0)::NUMERIC(10,2)) OVER (ORDER BY e.NumeroOrden) AS CostoAcumulado,
           tr.TramosRecorridos
      FROM etapa e
      LEFT JOIN parada p ON p.CodigoParada = e.CodigoParada
      LEFT JOIN LATERAL (
          SELECT COALESCE(SUM(t.Longitud), 0)::NUMERIC(12,2)                  AS DistanciaEtapaMetros,
                 COALESCE(SUM(nf.Elevacion - ni.Elevacion), 0)::NUMERIC(10,2) AS DesnivelEtapaMetros,
                 string_agg(v.Nombre || ' (T' || tr.NumeroTramo || ')', ' → ' ORDER BY tr.Secuencia) AS TramosRecorridos
            FROM transita tr
            JOIN tramo t      ON (t.CodigoVia, t.NumeroTramo) = (tr.CodigoVia, tr.NumeroTramo)
            JOIN via v        ON v.CodigoVia  = t.CodigoVia
            JOIN nodo_vial ni ON ni.CodigoNodo = t.CodigoNodoInicio
            JOIN nodo_vial nf ON nf.CodigoNodo = t.CodigoNodoFin
           WHERE (tr.NombreEstado, tr.NombreMunicipio, tr.NombreRuta, tr.NumeroOrden)
               = (e.NombreEstado, e.NombreMunicipio, e.NombreRuta, e.NumeroOrden)
      ) tr ON TRUE
     WHERE e.NombreEstado    = p_estado
       AND e.NombreMunicipio = p_municipio
       AND e.NombreRuta      = p_ruta
     ORDER BY e.NumeroOrden ASC;
$$;
COMMENT ON FUNCTION fn_vab02_calculadora_ruta(TEXT, TEXT, TEXT)
    IS 'VA-B-02 · Calculadora dinámica de tiempo, distancia, desnivel y costo por etapa · Autoría: Aaron Rojas';

-- ---------------------------------------------------------------------------
-- B.10 VA-B-03 · Búsqueda avanzada de rutas por equipamiento y accesibilidad (M-46)
-- Filtra rutas por territorio, dificultad, modo permitido en TODOS sus tramos,
-- trazado accesible (solo 'a nivel'/'rampa'), ausencia de cierres totales y
-- paradas activas vinculadas (etapa, tramo transitado o cercana a hito) que
-- cumplan el equipamiento y nivel mínimo de accesibilidad solicitados.
-- Uso: SELECT * FROM fn_vab03_buscar_rutas_accesibles(p_modo_permitido => 'vehículo adaptado', p_solo_trazado_acces => TRUE, p_techo => TRUE);
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_vab03_buscar_rutas_accesibles(
    p_estado              TEXT    DEFAULT NULL,
    p_dificultad          TEXT    DEFAULT NULL,
    p_modo_permitido      TEXT    DEFAULT NULL,
    p_solo_trazado_acces  BOOLEAN DEFAULT FALSE,
    p_sin_cierres_totales BOOLEAN DEFAULT FALSE,
    p_techo               BOOLEAN DEFAULT FALSE,
    p_iluminacion         BOOLEAN DEFAULT FALSE,
    p_taquilla            BOOLEAN DEFAULT FALSE,
    p_vigilancia          BOOLEAN DEFAULT FALSE,
    p_estacionamiento     BOOLEAN DEFAULT FALSE,
    p_bicicletero         BOOLEAN DEFAULT FALSE,
    p_nivel_accesib       TEXT    DEFAULT NULL
)
RETURNS TABLE (
    NombreEstado              TEXT,
    NombreMunicipio           TEXT,
    NombreRuta                TEXT,
    TipoRuta                  TEXT,
    NivelDificultad           TEXT,
    DuracionEstimada          BIGINT,
    DistanciaTotalMetros      NUMERIC,
    CostoBaseParadas          NUMERIC,
    TrazadosRuta              TEXT,
    ModosEnTodosLosTramos     TEXT,
    ParadasCompatibles        BIGINT,
    DetalleParadasCompatibles TEXT
)
LANGUAGE sql STABLE AS $$
    WITH tramos_por_ruta AS (
        SELECT DISTINCT tr.NombreEstado, tr.NombreMunicipio, tr.NombreRuta, tr.CodigoVia, tr.NumeroTramo
          FROM transita tr
    ),
    conteo_tramos AS (
        SELECT NombreEstado, NombreMunicipio, NombreRuta, COUNT(*) AS TotalTramos
          FROM tramos_por_ruta
         GROUP BY NombreEstado, NombreMunicipio, NombreRuta
    ),
    modos_por_ruta AS (
        SELECT tpr.NombreEstado, tpr.NombreMunicipio, tpr.NombreRuta, m.ModoPermitido
          FROM tramos_por_ruta tpr
          JOIN tramo_modo_permitido m
            ON (m.CodigoVia, m.NumeroTramo) = (tpr.CodigoVia, tpr.NumeroTramo)
          JOIN conteo_tramos ct
            ON (ct.NombreEstado, ct.NombreMunicipio, ct.NombreRuta)
             = (tpr.NombreEstado, tpr.NombreMunicipio, tpr.NombreRuta)
         GROUP BY tpr.NombreEstado, tpr.NombreMunicipio, tpr.NombreRuta, m.ModoPermitido, ct.TotalTramos
        HAVING COUNT(*) = ct.TotalTramos
    ),
    modos_comunes AS (
        SELECT NombreEstado,
               NombreMunicipio,
               NombreRuta,
               string_agg(ModoPermitido, ', ' ORDER BY ModoPermitido) AS ModosEnTodosLosTramos
          FROM modos_por_ruta
         GROUP BY NombreEstado, NombreMunicipio, NombreRuta
    )
    SELECT r.NombreEstado::TEXT,
           r.NombreMunicipio::TEXT,
           r.NombreRuta::TEXT,
           r.TipoRuta,
           r.NivelDificultad::TEXT,
           r.DuracionEstimada,
           r.DistanciaTotalMetros,
           r.CostoBaseParadas,
           tr_info.TrazadosRuta,
           mc.ModosEnTodosLosTramos,
           pc.ParadasCompatibles,
           pc.DetalleParadasCompatibles
      FROM v_ruta_resumen r
      LEFT JOIN modos_comunes mc
        ON (mc.NombreEstado, mc.NombreMunicipio, mc.NombreRuta)
         = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
      LEFT JOIN LATERAL (
          SELECT COUNT(*)                                                     AS TotalTramosDistintos,
                 COUNT(*) FILTER (WHERE t.Trazado NOT IN ('a nivel', 'rampa')) AS TramosNoAccesibles,
                 COUNT(*) FILTER (WHERE t.EstadoOperativo = 'cierre total')    AS TramosCierreTotal,
                 string_agg(DISTINCT t.Trazado, ', ' ORDER BY t.Trazado)       AS TrazadosRuta
            FROM tramos_por_ruta tpr
            JOIN tramo t ON (t.CodigoVia, t.NumeroTramo) = (tpr.CodigoVia, tpr.NumeroTramo)
           WHERE (tpr.NombreEstado, tpr.NombreMunicipio, tpr.NombreRuta)
               = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
      ) tr_info ON TRUE
      LEFT JOIN LATERAL (
          SELECT COUNT(*) AS ParadasCompatibles,
                 string_agg(p.Nombre || ' (' || p.Modalidad || ')', '; ' ORDER BY p.Nombre) AS DetalleParadasCompatibles
            FROM parada p
           WHERE p.EstadoOperativo = 'activa'
             AND p.CodigoParada IN (
                 SELECT e.CodigoParada
                   FROM etapa e
                  WHERE (e.NombreEstado, e.NombreMunicipio, e.NombreRuta)
                      = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
                    AND e.CodigoParada IS NOT NULL
                 UNION
                 SELECT a.CodigoParada
                   FROM tramos_por_ruta tpr
                   JOIN asociada_a a ON (a.CodigoVia, a.NumeroTramo) = (tpr.CodigoVia, tpr.NumeroTramo)
                  WHERE (tpr.NombreEstado, tpr.NombreMunicipio, tpr.NombreRuta)
                      = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
                 UNION
                 SELECT c.CodigoParada
                   FROM etapa e
                   JOIN cercana_a c
                     ON (c.EstadoHito, c.MunicipioHito, c.ParroquiaHito, c.NombreHito)
                      = (e.EstadoHito, e.MunicipioHito, e.ParroquiaHito, e.NombreHito)
                  WHERE (e.NombreEstado, e.NombreMunicipio, e.NombreRuta)
                      = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
                    AND e.NombreHito IS NOT NULL
             )
             AND (NOT COALESCE(p_techo,           FALSE) OR p.Techo)
             AND (NOT COALESCE(p_iluminacion,     FALSE) OR p.Iluminacion)
             AND (NOT COALESCE(p_taquilla,        FALSE) OR p.Taquilla)
             AND (NOT COALESCE(p_vigilancia,      FALSE) OR p.Vigilancia)
             AND (NOT COALESCE(p_estacionamiento, FALSE) OR p.Estacionamiento)
             AND (NOT COALESCE(p_bicicletero,     FALSE) OR p.Bicicletero)
             AND (p_nivel_accesib IS NULL
                  OR (LOWER(p_nivel_accesib) = 'alta'  AND p.NivelAccesibilidad = 'alta')
                  OR (LOWER(p_nivel_accesib) = 'media' AND p.NivelAccesibilidad IN ('alta', 'media'))
                  OR (LOWER(p_nivel_accesib) = 'baja'  AND p.NivelAccesibilidad IN ('alta', 'media', 'baja')))
      ) pc ON TRUE
     WHERE (p_estado     IS NULL OR LOWER(r.NombreEstado)    = LOWER(p_estado))
       AND (p_dificultad IS NULL OR LOWER(r.NivelDificultad) = LOWER(p_dificultad))
       AND (p_modo_permitido IS NULL OR EXISTS (
           SELECT 1
             FROM modos_por_ruta mpr
            WHERE (mpr.NombreEstado, mpr.NombreMunicipio, mpr.NombreRuta)
                = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
              AND LOWER(mpr.ModoPermitido) = LOWER(p_modo_permitido)
       ))
       AND (NOT COALESCE(p_solo_trazado_acces,  FALSE)
            OR (tr_info.TotalTramosDistintos > 0 AND tr_info.TramosNoAccesibles = 0))
       AND (NOT COALESCE(p_sin_cierres_totales, FALSE)
            OR tr_info.TramosCierreTotal = 0)
       AND (NOT (COALESCE(p_techo, FALSE) OR COALESCE(p_iluminacion, FALSE)
                 OR COALESCE(p_taquilla, FALSE) OR COALESCE(p_vigilancia, FALSE)
                 OR COALESCE(p_estacionamiento, FALSE) OR COALESCE(p_bicicletero, FALSE)
                 OR p_nivel_accesib IS NOT NULL)
            OR pc.ParadasCompatibles > 0)
     ORDER BY r.NombreEstado, r.NombreMunicipio, r.DuracionEstimada, r.NombreRuta;
$$;
COMMENT ON FUNCTION fn_vab03_buscar_rutas_accesibles(
    TEXT, TEXT, TEXT, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, TEXT
) IS 'VA-B-03 · Búsqueda avanzada de rutas por equipamiento de paradas y accesibilidad vial · Autoría: Aaron Rojas';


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