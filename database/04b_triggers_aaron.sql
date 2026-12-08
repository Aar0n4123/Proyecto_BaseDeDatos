-- ============================================================================
-- RutasVenezuela · Segunda entrega · Grupo 5 · NRC 17392
-- 04b_triggers_aaron.sql — Módulo B: FK entre módulos y restricciones explícitas
-- Autoría: Aaron Rojas
-- Requiere: 01, 02 y 03 ya ejecutados (las 46 tablas existen).
-- ============================================================================

-- ---------------------------------------------------------------------------
-- PARTE 1 · FK hacia los módulos A y C (ALTER TABLE)
-- Mismos nombres y acciones referenciales que el autor creó en Supabase.
-- ---------------------------------------------------------------------------

-- RUTA → MUNICIPIO (SE_ORIGINA_EN, identificante). RESTRICT: REQ-A-02 D.
ALTER TABLE ruta
    ADD CONSTRAINT fk_ruta_municipio FOREIGN KEY (NombreEstado, NombreMunicipio)
        REFERENCES municipio (NombreEstado, NombreMunicipio) ON UPDATE CASCADE ON DELETE RESTRICT;

-- CLASIFICA_RUTA → CATEGORIA. RESTRICT: REQ-A-05 D.
ALTER TABLE clasifica_ruta
    ADD CONSTRAINT fk_clasificaruta_categoria FOREIGN KEY (NombreCategoria)
        REFERENCES categoria (NombreCategoria) ON UPDATE CASCADE ON DELETE RESTRICT;

-- RUTA_DINAMICA → VISITANTE (CREA, (1,1)).
ALTER TABLE ruta_dinamica
    ADD CONSTRAINT fk_rutadinamica_visitante FOREIGN KEY (TipoDocumento, NumeroDocumento)
        REFERENCES visitante (TipoDocumento, NumeroDocumento) ON UPDATE CASCADE ON DELETE RESTRICT;

-- ETAPA → HITO (EN_HITO, (0,1)). RESTRICT: REQ-A-04 D.
ALTER TABLE etapa
    ADD CONSTRAINT fk_etapa_hito FOREIGN KEY (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito)
        REFERENCES hito (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito)
        ON UPDATE CASCADE ON DELETE RESTRICT;

-- CERCANA_A → HITO.
ALTER TABLE cercana_a
    ADD CONSTRAINT fk_cercana_hito FOREIGN KEY (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito)
        REFERENCES hito (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito)
        ON UPDATE CASCADE ON DELETE CASCADE;

-- INCIDENCIA → HITO (AFECTA_HITO, (0,1)) y → USUARIO (REPORTA, (1,1)).
ALTER TABLE incidencia
    ADD CONSTRAINT fk_incidencia_hito FOREIGN KEY (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito)
        REFERENCES hito (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito)
        ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE incidencia
    ADD CONSTRAINT fk_incidencia_usuario FOREIGN KEY (IdUsuarioReporta)
        REFERENCES usuario (IdUsuario) ON UPDATE CASCADE ON DELETE RESTRICT;

-- GESTIONA → FUNCIONARIO. RESTRICT: REQ-C-09 D, el historial de gestión se conserva.
ALTER TABLE gestiona
    ADD CONSTRAINT fk_gestiona_funcionario FOREIGN KEY (CedulaFuncionario)
        REFERENCES funcionario (CedulaFuncionario) ON UPDATE CASCADE ON DELETE RESTRICT;

-- NOTIFICACION → USUARIO (RECIBE, (1,1)).
ALTER TABLE notificacion
    ADD CONSTRAINT fk_notificacion_usuario FOREIGN KEY (IdUsuario)
        REFERENCES usuario (IdUsuario) ON UPDATE CASCADE ON DELETE CASCADE;


-- ---------------------------------------------------------------------------
-- PARTE 2 · Funciones y triggers base del módulo B
-- Versión inicial exportada desde Supabase el 30/11/2026 (pg_get_functiondef y
-- pg_get_triggerdef). Las correcciones y triggers adicionales posteriores
-- (RR-B-05, RR-B-08, RR-B-09, RR-B-10, RR-B-11, RR-B-12, RR-B-13, RR-B-14 y
-- REQ-B-08) se aplican en la PARTE 3 al final de este archivo.
-- Autoría: Aaron Rojas.
--
-- Qué cubre cada uno:
--   fn_validar_integridad_ruta_completa · RR-B-03 (especialización total) y RR-B-04
--       (≥ 1 categoría y ≥ 2 etapas), como triggers de restricción DIFERIDOS (se
--       verifican al COMMIT para poder insertar la ruta, su subclase, categorías y etapas
--       en la misma transacción).
--   fn_validar_disjuncion_ruta          · RR-B-03 (disjunción fija/dinámica).
--   fn_validar_secuencia_etapa          · RR-B-07 (numeración 1..n y etapa 1 con traslado 0).
--   fn_validar_continuidad_transita     · RR-B-08 (secuencia consecutiva y continuidad de nodos).
--   fn_incidencia_pre_insert / post_insert · RR-B-11 (b): si reporta un funcionario, la
--       incidencia nace «activo» y la gestiona él mismo.
--   fn_cerrar_incidencia_gestiona       · RR-B-12 (a): al registrar el cierre, la incidencia
--       pasa a «resuelto».
--   fn_gestionar_prorroga               · RR-B-13 (b, c): prórrogas con fechas crecientes y
--       número correlativo automático; no se prorroga una incidencia resuelta.
--   fn_impacto_y_notificacion_incidencia · VA-B-01: notificación al activarse una incidencia
--       y cierre total del tramo ante una incidencia crítica.
-- ---------------------------------------------------------------------------

-- fn_cerrar_incidencia_gestiona
CREATE OR REPLACE FUNCTION public.fn_cerrar_incidencia_gestiona()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
    IF NEW.FechaHoraCierre IS NOT NULL AND OLD.FechaHoraCierre IS NULL THEN
        UPDATE INCIDENCIA
        SET Estatus = 'resuelto'
        WHERE NumeroReporte = NEW.NumeroReporte;
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_gestionar_prorroga
CREATE OR REPLACE FUNCTION public.fn_gestionar_prorroga()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
    v_fecha_actual TIMESTAMP;
    v_estatus_actual VARCHAR(20);
    v_max_prorroga INT;
BEGIN
    SELECT FechaEstimadaResolucion, Estatus
    INTO v_fecha_actual, v_estatus_actual
    FROM INCIDENCIA
    WHERE NumeroReporte = NEW.NumeroReporte;

    IF v_estatus_actual = 'resuelto' THEN
        RAISE EXCEPTION 'No se puede registrar una prórroga sobre la incidencia #% porque ya está resuelta.', NEW.NumeroReporte;
    END IF;

    IF NEW.NuevaFechaResolucion <= v_fecha_actual THEN
        RAISE EXCEPTION 'La NuevaFechaResolucion (%) debe ser estrictamente posterior a la fecha estimada vigente (%).', NEW.NuevaFechaResolucion, v_fecha_actual;
    END IF;

    SELECT COALESCE(MAX(NumeroProrroga), 0) INTO v_max_prorroga
    FROM PRORROGA
    WHERE NumeroReporte = NEW.NumeroReporte;

    NEW.NumeroProrroga := v_max_prorroga + 1;

    UPDATE INCIDENCIA
    SET FechaEstimadaResolucion = NEW.NuevaFechaResolucion
    WHERE NumeroReporte = NEW.NumeroReporte;

    RETURN NEW;
END;
$function$;

-- fn_impacto_y_notificacion_incidencia
CREATE OR REPLACE FUNCTION public.fn_impacto_y_notificacion_incidencia()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
    v_otras_criticas INT;
    v_titulo VARCHAR(120);
    v_tipo VARCHAR(30);
BEGIN
    -- A) Actualización de EstadoOperativo en TRAMO si la incidencia es crítica
    IF NEW.CodigoVia IS NOT NULL AND NEW.NumeroTramo IS NOT NULL THEN
        IF NEW.Estatus = 'activo' AND NEW.Severidad = 'crítico' THEN
            UPDATE TRAMO
            SET EstadoOperativo = 'cierre total'
            WHERE CodigoVia = NEW.CodigoVia AND NumeroTramo = NEW.NumeroTramo;
        ELSIF NEW.Estatus = 'resuelto' THEN
            SELECT COUNT(*) INTO v_otras_criticas
            FROM INCIDENCIA
            WHERE CodigoVia = NEW.CodigoVia
              AND NumeroTramo = NEW.NumeroTramo
              AND Estatus = 'activo'
              AND Severidad = 'crítico'
              AND NumeroReporte <> NEW.NumeroReporte;

            IF v_otras_criticas = 0 THEN
                UPDATE TRAMO
                SET EstadoOperativo = 'habilitado'
                WHERE CodigoVia = NEW.CodigoVia AND NumeroTramo = NEW.NumeroTramo;
            END IF;
        END IF;
    END IF;

    -- B) Emisión de notificación automática cuando la incidencia pasa a 'activo'
    IF NEW.Estatus = 'activo' AND (TG_OP = 'INSERT' OR OLD.Estatus <> 'activo') THEN
        IF NEW.NombreHito IS NOT NULL THEN
            v_tipo := 'hito_cerrado';
            v_titulo := 'Incidencia activa en hito: ' || NEW.NombreHito;
        ELSE
            v_tipo := 'obstáculo_ruta';
            v_titulo := 'Incidencia vial en vía ' || NEW.CodigoVia || ' (Tramo ' || NEW.NumeroTramo || ')';
        END IF;

        -- Notificar al usuario reportante
        INSERT INTO NOTIFICACION (Titulo, Mensaje, TipoNotificacion, IdUsuario)
        VALUES (v_titulo, NEW.Narrativa, v_tipo, NEW.IdUsuarioReporta);
    END IF;

    RETURN NEW;
END;
$function$;

-- fn_incidencia_post_insert
CREATE OR REPLACE FUNCTION public.fn_incidencia_post_insert()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
    v_cedula VARCHAR(20);
BEGIN
    SELECT CedulaFuncionario INTO v_cedula
    FROM FUNCIONARIO
    WHERE IdUsuario = NEW.IdUsuarioReporta;

    IF v_cedula IS NOT NULL THEN
        INSERT INTO GESTIONA (NumeroReporte, CedulaFuncionario, FechaHoraValidacion)
        VALUES (NEW.NumeroReporte, v_cedula, CURRENT_TIMESTAMP);
    END IF;

    RETURN NEW;
END;
$function$;

-- fn_incidencia_pre_insert
CREATE OR REPLACE FUNCTION public.fn_incidencia_pre_insert()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
    IF EXISTS (SELECT 1 FROM FUNCIONARIO WHERE IdUsuario = NEW.IdUsuarioReporta) THEN
        NEW.Estatus := 'activo';
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_validar_continuidad_transita
CREATE OR REPLACE FUNCTION public.fn_validar_continuidad_transita()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
    v_max_seq INT;
    v_via_ant VARCHAR(20);
    v_tramo_ant INT;
    v_nodo_fin_ant VARCHAR(20);
    v_nodo_ini_nuevo VARCHAR(20);
BEGIN
    SELECT COALESCE(MAX(Secuencia), 0) INTO v_max_seq
    FROM TRANSITA
    WHERE NombreEstado = NEW.NombreEstado
      AND NombreMunicipio = NEW.NombreMunicipio
      AND NombreRuta = NEW.NombreRuta
      AND NumeroOrden = NEW.NumeroOrden;

    IF NEW.Secuencia <> v_max_seq + 1 THEN
        RAISE EXCEPTION 'La Secuencia en TRANSITA debe ser consecutiva (% esperado, % recibido).', v_max_seq + 1, NEW.Secuencia;
    END IF;

    IF v_max_seq > 0 THEN
        SELECT CodigoVia, NumeroTramo INTO v_via_ant, v_tramo_ant
        FROM TRANSITA
        WHERE NombreEstado = NEW.NombreEstado
          AND NombreMunicipio = NEW.NombreMunicipio
          AND NombreRuta = NEW.NombreRuta
          AND NumeroOrden = NEW.NumeroOrden
          AND Secuencia = v_max_seq;

        SELECT CodigoNodoFin INTO v_nodo_fin_ant
        FROM TRAMO WHERE CodigoVia = v_via_ant AND NumeroTramo = v_tramo_ant;

        SELECT CodigoNodoInicio INTO v_nodo_ini_nuevo
        FROM TRAMO WHERE CodigoVia = NEW.CodigoVia AND NumeroTramo = NEW.NumeroTramo;

        IF v_nodo_fin_ant <> v_nodo_ini_nuevo THEN
            RAISE EXCEPTION 'Discontinuidad vial: el tramo anterior termina en el nodo % pero el nuevo tramo inicia en %.', v_nodo_fin_ant, v_nodo_ini_nuevo;
        END IF;
    END IF;

    RETURN NEW;
END;
$function$;

-- fn_validar_disjuncion_ruta
CREATE OR REPLACE FUNCTION public.fn_validar_disjuncion_ruta()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
    IF TG_TABLE_NAME = 'ruta_fija' THEN
        IF EXISTS (
            SELECT 1 FROM RUTA_DINAMICA
            WHERE NombreEstado = NEW.NombreEstado
              AND NombreMunicipio = NEW.NombreMunicipio
              AND NombreRuta = NEW.NombreRuta
        ) THEN
            RAISE EXCEPTION 'La ruta "%" ya existe como RUTA_DINAMICA. No puede ser fija y dinámica a la vez.', NEW.NombreRuta;
        END IF;
    ELSIF TG_TABLE_NAME = 'ruta_dinamica' THEN
        IF EXISTS (
            SELECT 1 FROM RUTA_FIJA
            WHERE NombreEstado = NEW.NombreEstado
              AND NombreMunicipio = NEW.NombreMunicipio
              AND NombreRuta = NEW.NombreRuta
        ) THEN
            RAISE EXCEPTION 'La ruta "%" ya existe como RUTA_FIJA. No puede ser dinámica y fija a la vez.', NEW.NombreRuta;
        END IF;
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_validar_integridad_ruta_completa
CREATE OR REPLACE FUNCTION public.fn_validar_integridad_ruta_completa()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
    v_estado VARCHAR(80);
    v_municipio VARCHAR(80);
    v_ruta VARCHAR(120);
    v_es_fija BOOLEAN;
    v_es_dinamica BOOLEAN;
    v_cant_categorias INT;
    v_cant_etapas INT;
BEGIN
    IF TG_TABLE_NAME = 'clasifica_ruta' THEN
        v_estado := COALESCE(NEW.EstadoRuta, OLD.EstadoRuta);
        v_municipio := COALESCE(NEW.MunicipioRuta, OLD.MunicipioRuta);
        v_ruta := COALESCE(NEW.NombreRuta, OLD.NombreRuta);
    ELSE
        v_estado := COALESCE(NEW.NombreEstado, OLD.NombreEstado);
        v_municipio := COALESCE(NEW.NombreMunicipio, OLD.NombreMunicipio);
        v_ruta := COALESCE(NEW.NombreRuta, OLD.NombreRuta);
    END IF;

    -- Si la ruta padre fue eliminada en cascada, no es necesario validar
    IF NOT EXISTS (
        SELECT 1 FROM RUTA 
        WHERE NombreEstado = v_estado AND NombreMunicipio = v_municipio AND NombreRuta = v_ruta
    ) THEN
        RETURN NULL;
    END IF;

    SELECT EXISTS (SELECT 1 FROM RUTA_FIJA WHERE NombreEstado = v_estado AND NombreMunicipio = v_municipio AND NombreRuta = v_ruta) INTO v_es_fija;
    SELECT EXISTS (SELECT 1 FROM RUTA_DINAMICA WHERE NombreEstado = v_estado AND NombreMunicipio = v_municipio AND NombreRuta = v_ruta) INTO v_es_dinamica;

    IF NOT (v_es_fija OR v_es_dinamica) THEN
        RAISE EXCEPTION 'Integridad de Ruta (%): Debe especializarse como RUTA_FIJA o RUTA_DINAMICA antes de confirmar la transacción.', v_ruta;
    END IF;

    SELECT COUNT(*) INTO v_cant_categorias
    FROM CLASIFICA_RUTA
    WHERE EstadoRuta = v_estado AND MunicipioRuta = v_municipio AND NombreRuta = v_ruta;

    IF v_cant_categorias < 1 THEN
        RAISE EXCEPTION 'Integridad de Ruta (%): Debe tener al menos 1 categoría asignada en CLASIFICA_RUTA.', v_ruta;
    END IF;

    SELECT COUNT(*) INTO v_cant_etapas
    FROM ETAPA
    WHERE NombreEstado = v_estado AND NombreMunicipio = v_municipio AND NombreRuta = v_ruta;

    IF v_cant_etapas < 2 THEN
        RAISE EXCEPTION 'Integridad de Ruta (%): Debe contener al menos 2 etapas registradas en ETAPA (actual: %).', v_ruta, v_cant_etapas;
    END IF;

    RETURN NULL;
END;
$function$;

-- fn_validar_secuencia_etapa
CREATE OR REPLACE FUNCTION public.fn_validar_secuencia_etapa()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
    v_max_orden INT;
BEGIN
    SELECT COALESCE(MAX(NumeroOrden), 0) INTO v_max_orden
    FROM ETAPA
    WHERE NombreEstado = NEW.NombreEstado
      AND NombreMunicipio = NEW.NombreMunicipio
      AND NombreRuta = NEW.NombreRuta;

    IF NEW.NumeroOrden <> v_max_orden + 1 THEN
        RAISE EXCEPTION 'El NumeroOrden de la etapa debe ser consecutivo (% esperado, % recibido).', v_max_orden + 1, NEW.NumeroOrden;
    END IF;

    IF NEW.NumeroOrden = 1 AND NEW.TiempoTraslado <> 0 THEN
        RAISE EXCEPTION 'La etapa inicial (NumeroOrden = 1) debe tener TiempoTraslado = 0.';
    END IF;

    RETURN NEW;
END;
$function$;


-- Triggers

DROP TRIGGER IF EXISTS trg_clasificaruta_minimo_tx ON public.clasifica_ruta;
CREATE CONSTRAINT TRIGGER trg_clasificaruta_minimo_tx AFTER DELETE ON public.clasifica_ruta DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_validar_integridad_ruta_completa();

DROP TRIGGER IF EXISTS trg_etapa_minimo_tx ON public.etapa;
CREATE CONSTRAINT TRIGGER trg_etapa_minimo_tx AFTER DELETE ON public.etapa DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_validar_integridad_ruta_completa();

DROP TRIGGER IF EXISTS trg_etapa_orden_secuencial ON public.etapa;
CREATE TRIGGER trg_etapa_orden_secuencial BEFORE INSERT ON public.etapa FOR EACH ROW EXECUTE FUNCTION fn_validar_secuencia_etapa();

DROP TRIGGER IF EXISTS trg_gestiona_cierre_incidencia ON public.gestiona;
CREATE TRIGGER trg_gestiona_cierre_incidencia AFTER UPDATE ON public.gestiona FOR EACH ROW EXECUTE FUNCTION fn_cerrar_incidencia_gestiona();

DROP TRIGGER IF EXISTS trg_incidencia_estado_y_alertas ON public.incidencia;
CREATE TRIGGER trg_incidencia_estado_y_alertas AFTER INSERT OR UPDATE ON public.incidencia FOR EACH ROW EXECUTE FUNCTION fn_impacto_y_notificacion_incidencia();

DROP TRIGGER IF EXISTS trg_incidencia_post_insert ON public.incidencia;
CREATE TRIGGER trg_incidencia_post_insert AFTER INSERT ON public.incidencia FOR EACH ROW EXECUTE FUNCTION fn_incidencia_post_insert();

DROP TRIGGER IF EXISTS trg_incidencia_pre_insert ON public.incidencia;
CREATE TRIGGER trg_incidencia_pre_insert BEFORE INSERT ON public.incidencia FOR EACH ROW EXECUTE FUNCTION fn_incidencia_pre_insert();

DROP TRIGGER IF EXISTS trg_prorroga_actualiza_incidencia ON public.prorroga;
CREATE TRIGGER trg_prorroga_actualiza_incidencia BEFORE INSERT ON public.prorroga FOR EACH ROW EXECUTE FUNCTION fn_gestionar_prorroga();

DROP TRIGGER IF EXISTS trg_ruta_dinamica_disjuncion ON public.ruta_dinamica;
CREATE TRIGGER trg_ruta_dinamica_disjuncion BEFORE INSERT OR UPDATE ON public.ruta_dinamica FOR EACH ROW EXECUTE FUNCTION fn_validar_disjuncion_ruta();

DROP TRIGGER IF EXISTS trg_ruta_fija_disjuncion ON public.ruta_fija;
CREATE TRIGGER trg_ruta_fija_disjuncion BEFORE INSERT OR UPDATE ON public.ruta_fija FOR EACH ROW EXECUTE FUNCTION fn_validar_disjuncion_ruta();

DROP TRIGGER IF EXISTS trg_ruta_integridad_tx ON public.ruta;
CREATE CONSTRAINT TRIGGER trg_ruta_integridad_tx AFTER INSERT ON public.ruta DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_validar_integridad_ruta_completa();

DROP TRIGGER IF EXISTS trg_transita_continuidad_vial ON public.transita;
CREATE TRIGGER trg_transita_continuidad_vial BEFORE INSERT ON public.transita FOR EACH ROW EXECUTE FUNCTION fn_validar_continuidad_transita();


-- ============================================================================
-- PARTE 3 · Correcciones y triggers complementarios del módulo B
-- Autoría: Aaron Rojas
--
-- Se puede ejecutar de forma independiente sobre una base que ya tenga
-- cargadas las Partes 1 y 2 (y 04c para fn_tipo_actor).
--
-- Resumen de cambios incluidos:
--   1. fn_validar_continuidad_transita (B-1, RR-B-08): acepta compartir
--      cualquier nodo extremo (inicio o fin) con el tramo anterior.
--   2. fn_incidencia_pre_insert (B-2 y B-3, RR-B-10 y RR-B-11 a): usa
--      fn_tipo_actor; fuerza 'activo' para funcionario, 'preliminar' para
--      visitante/guía, y rechaza comercio/institución.
--   3. fn_gestionar_prorroga (B-5 y B-6, REQ-B-08 y RE-18): rechaza toda
--      incidencia que no esté 'activo'; conserva FechaEstimadaResolucion
--      original en INCIDENCIA y compara contra GREATEST(original, última prórroga).
--   4. GESTIONA (B-4, RR-B-11 a y RR-B-12 b): valida FechaHoraValidacion >=
--      FechaHoraDeteccion (BEFORE INSERT/UPDATE) y pasa 'preliminar' a 'activo'
--      al insertar en GESTIONA (AFTER INSERT).
--   5. PRORROGA (B-7, REQ-B-08): inmutable (impide UPDATE y DELETE salvo
--      borrado en cascada cuando la incidencia padre ya no existe).
--   6. RR-B-05 (triggers diferidos): VIA >= 1 TRAMO, TRAMO >= 1 modo permitido,
--      PARADA >= 1 tramo en ASOCIADA_A, RUTA_DINAMICA >= 1 preferencia.
--   7. RR-B-09 (RE-25): en ETAPA, si NumeroOrden = 1 y es hito, su estado y
--      municipio deben coincidir con el origen de la ruta.
--   8. RR-B-14 a (RE-23, diferido en PARADA y ASOCIADA_A): una parada 'activa'
--      debe tener al menos un tramo asociado que no esté en 'cierre total'.
--   9. VA-B-01 (notificaciones integrales de incidencias en fn_impacto_y_notificacion_incidencia):
--      · Reporte preliminar (visitante o guía): acuse al reportante indicando que está
--        siendo verificado por un funcionario + alerta a todos los funcionarios e instituciones.
--      · Reporte directo de funcionario (nace 'activo'): confirmación al reportante + alerta
--        al resto de funcionarios y a todas las instituciones.
--      · Verificación/activación ('preliminar' -> 'activo'): notificación al reportante
--        (visitante o guía), a los funcionarios y a las instituciones.
--      Conserva el cierre/reapertura automática de tramos críticos.
-- ============================================================================

-- ---------------------------------------------------------------------------
-- 3.1 (B-1 · RR-B-08) Continuidad vial bidireccional en TRANSITA
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_validar_continuidad_transita()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
    v_max_seq        INT;
    v_via_ant        VARCHAR(20);
    v_tramo_ant      INT;
    v_nodo_ini_ant   VARCHAR(20);
    v_nodo_fin_ant   VARCHAR(20);
    v_nodo_ini_nuevo VARCHAR(20);
    v_nodo_fin_nuevo VARCHAR(20);
BEGIN
    SELECT COALESCE(MAX(Secuencia), 0) INTO v_max_seq
    FROM TRANSITA
    WHERE NombreEstado = NEW.NombreEstado
      AND NombreMunicipio = NEW.NombreMunicipio
      AND NombreRuta = NEW.NombreRuta
      AND NumeroOrden = NEW.NumeroOrden;

    IF NEW.Secuencia <> v_max_seq + 1 THEN
        RAISE EXCEPTION 'La Secuencia en TRANSITA debe ser consecutiva (% esperado, % recibido).', v_max_seq + 1, NEW.Secuencia;
    END IF;

    IF v_max_seq > 0 THEN
        SELECT CodigoVia, NumeroTramo INTO v_via_ant, v_tramo_ant
        FROM TRANSITA
        WHERE NombreEstado = NEW.NombreEstado
          AND NombreMunicipio = NEW.NombreMunicipio
          AND NombreRuta = NEW.NombreRuta
          AND NumeroOrden = NEW.NumeroOrden
          AND Secuencia = v_max_seq;

        SELECT CodigoNodoInicio, CodigoNodoFin INTO v_nodo_ini_ant, v_nodo_fin_ant
        FROM TRAMO WHERE CodigoVia = v_via_ant AND NumeroTramo = v_tramo_ant;

        SELECT CodigoNodoInicio, CodigoNodoFin INTO v_nodo_ini_nuevo, v_nodo_fin_nuevo
        FROM TRAMO WHERE CodigoVia = NEW.CodigoVia AND NumeroTramo = NEW.NumeroTramo;

        IF NOT (
            v_nodo_ini_nuevo IN (v_nodo_ini_ant, v_nodo_fin_ant)
            OR v_nodo_fin_nuevo IN (v_nodo_ini_ant, v_nodo_fin_ant)
        ) THEN
            RAISE EXCEPTION 'RR-B-08: Discontinuidad vial: el tramo anterior (%-#%, nodos %/%) no comparte ningún nodo extremo con el nuevo tramo (%-#%, nodos %/%).',
                v_via_ant, v_tramo_ant, v_nodo_ini_ant, v_nodo_fin_ant,
                NEW.CodigoVia, NEW.NumeroTramo, v_nodo_ini_nuevo, v_nodo_fin_nuevo;
        END IF;
    END IF;

    RETURN NEW;
END;
$function$;
COMMENT ON FUNCTION public.fn_validar_continuidad_transita() IS 'RR-B-08 (RE-21): secuencia consecutiva y nodo extremo compartido en TRANSITA · Autoría: Aaron Rojas';

-- ---------------------------------------------------------------------------
-- 3.2 (B-2 y B-3 · RR-B-10 y RR-B-11 a) Control de actor reportante y estatus inicial
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_incidencia_pre_insert()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
    v_tipo VARCHAR;
BEGIN
    v_tipo := fn_tipo_actor(NEW.IdUsuarioReporta);

    IF v_tipo = 'funcionario' THEN
        NEW.Estatus := 'activo';
    ELSIF v_tipo IN ('visitante', 'guia') THEN
        NEW.Estatus := 'preliminar';
    ELSE
        RAISE EXCEPTION 'RR-B-10: solo un visitante, un guía o un funcionario puede reportar incidencias (el usuario % es %).',
            NEW.IdUsuarioReporta, COALESCE(v_tipo, 'desconocido');
    END IF;

    RETURN NEW;
END;
$function$;
COMMENT ON FUNCTION public.fn_incidencia_pre_insert() IS 'RR-B-10 y RR-B-11 (a): valida reportante y fuerza estatus inicial · Autoría: Aaron Rojas';

-- ---------------------------------------------------------------------------
-- 3.3 (B-5 y B-6 · REQ-B-08 y RE-18) Prórrogas solo en activas y sin sobrescribir fecha original
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_gestionar_prorroga()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
    v_fecha_original TIMESTAMP;
    v_estatus_actual VARCHAR(20);
    v_max_prorroga   INT;
    v_max_fecha_pror TIMESTAMP;
    v_fecha_ref      TIMESTAMP;
BEGIN
    SELECT FechaEstimadaResolucion, Estatus
    INTO v_fecha_original, v_estatus_actual
    FROM INCIDENCIA
    WHERE NumeroReporte = NEW.NumeroReporte;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'La incidencia #% no existe.', NEW.NumeroReporte;
    END IF;

    IF v_estatus_actual <> 'activo' THEN
        RAISE EXCEPTION 'REQ-B-08: solo se puede registrar una prórroga sobre una incidencia activa (la incidencia #% está «%»).',
            NEW.NumeroReporte, v_estatus_actual;
    END IF;

    SELECT COALESCE(MAX(NumeroProrroga), 0), MAX(NuevaFechaResolucion)
    INTO v_max_prorroga, v_max_fecha_pror
    FROM PRORROGA
    WHERE NumeroReporte = NEW.NumeroReporte;

    v_fecha_ref := GREATEST(v_fecha_original, COALESCE(v_max_fecha_pror, v_fecha_original));

    IF NEW.NuevaFechaResolucion <= v_fecha_ref THEN
        RAISE EXCEPTION 'RE-18: La NuevaFechaResolucion (%) debe ser estrictamente posterior a la fecha vigente (%).',
            NEW.NuevaFechaResolucion, v_fecha_ref;
    END IF;

    NEW.NumeroProrroga := v_max_prorroga + 1;

    RETURN NEW;
END;
$function$;
COMMENT ON FUNCTION public.fn_gestionar_prorroga() IS 'REQ-B-08 y RE-18: prórroga solo en activas, fechas crecientes sin alterar FechaEstimadaResolucion · Autoría: Aaron Rojas';

-- ---------------------------------------------------------------------------
-- 3.4 (B-4 · RR-B-11 a y RR-B-12 b) Triggers en GESTIONA
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_gestiona_validar_fecha()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
    v_fecha_deteccion TIMESTAMP;
BEGIN
    SELECT FechaHoraDeteccion INTO v_fecha_deteccion
    FROM INCIDENCIA
    WHERE NumeroReporte = NEW.NumeroReporte;

    IF FOUND AND NEW.FechaHoraValidacion < v_fecha_deteccion THEN
        RAISE EXCEPTION 'RR-B-12: la FechaHoraValidacion (%) no puede ser anterior a la FechaHoraDeteccion (%) de la incidencia #%.',
            NEW.FechaHoraValidacion, v_fecha_deteccion, NEW.NumeroReporte;
    END IF;

    RETURN NEW;
END;
$function$;
COMMENT ON FUNCTION public.fn_gestiona_validar_fecha() IS 'RR-B-12 (b): FechaHoraValidacion >= FechaHoraDeteccion · Autoría: Aaron Rojas';

DROP TRIGGER IF EXISTS trg_gestiona_validar_fecha ON public.gestiona;
CREATE TRIGGER trg_gestiona_validar_fecha
    BEFORE INSERT OR UPDATE OF FechaHoraValidacion ON public.gestiona
    FOR EACH ROW EXECUTE FUNCTION fn_gestiona_validar_fecha();

CREATE OR REPLACE FUNCTION public.fn_gestiona_activar_incidencia()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path = public, extensions
AS $function$
BEGIN
    IF NEW.FechaHoraCierre IS NOT NULL THEN
        UPDATE INCIDENCIA
        SET Estatus = 'resuelto'
        WHERE NumeroReporte = NEW.NumeroReporte
          AND Estatus IN ('preliminar', 'activo');
    ELSE
        UPDATE INCIDENCIA
        SET Estatus = 'activo'
        WHERE NumeroReporte = NEW.NumeroReporte
          AND Estatus = 'preliminar';
    END IF;
    RETURN NEW;
END;
$function$;
COMMENT ON FUNCTION public.fn_gestiona_activar_incidencia() IS 'RR-B-11 (a): al registrar gestión abierta pasa preliminar->activo; si nace cerrada (descarte) pasa a resuelto · Autoría: Aaron Rojas';

DROP TRIGGER IF EXISTS trg_gestiona_activar_incidencia ON public.gestiona;
CREATE TRIGGER trg_gestiona_activar_incidencia
    AFTER INSERT ON public.gestiona
    FOR EACH ROW EXECUTE FUNCTION fn_gestiona_activar_incidencia();

-- ---------------------------------------------------------------------------
-- 3.5 (B-7 · REQ-B-08) Inmutabilidad de PRORROGA
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_prorroga_inmutable()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
    IF TG_OP = 'DELETE' THEN
        -- Si la incidencia padre ya no existe (eliminación en cascada), permitir el borrado
        IF NOT EXISTS (SELECT 1 FROM INCIDENCIA WHERE NumeroReporte = OLD.NumeroReporte) THEN
            RETURN OLD;
        END IF;
        RAISE EXCEPTION 'REQ-B-08: las prórrogas son inmutables y no pueden eliminarse (incidencia #%, prórroga #%).',
            OLD.NumeroReporte, OLD.NumeroProrroga;
    END IF;

    RAISE EXCEPTION 'REQ-B-08: las prórrogas son inmutables y no pueden modificarse (incidencia #%, prórroga #%).',
        OLD.NumeroReporte, OLD.NumeroProrroga;
END;
$function$;
COMMENT ON FUNCTION public.fn_prorroga_inmutable() IS 'REQ-B-08: impide UPDATE/DELETE directo en PRORROGA · Autoría: Aaron Rojas';

DROP TRIGGER IF EXISTS trg_prorroga_inmutable ON public.prorroga;
CREATE TRIGGER trg_prorroga_inmutable
    BEFORE UPDATE OR DELETE ON public.prorroga
    FOR EACH ROW EXECUTE FUNCTION fn_prorroga_inmutable();

-- ---------------------------------------------------------------------------
-- 3.6 (RR-B-05) Participaciones totales diferidas:
--     VIA >= 1 TRAMO · TRAMO >= 1 modo · PARADA >= 1 tramo · RUTA_DINAMICA >= 1 preferencia
-- ---------------------------------------------------------------------------

-- (a) Toda VIA tiene al menos un TRAMO
CREATE OR REPLACE FUNCTION public.fn_rrb05_via_tiene_tramo()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
    v_codigo_via VARCHAR(20);
BEGIN
    IF TG_TABLE_NAME = 'via' THEN
        v_codigo_via := NEW.CodigoVia;
    ELSE
        IF TG_OP = 'UPDATE' AND NEW.CodigoVia = OLD.CodigoVia THEN
            RETURN NULL;
        END IF;
        v_codigo_via := OLD.CodigoVia;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM VIA WHERE CodigoVia = v_codigo_via) THEN
        RETURN NULL;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM TRAMO WHERE CodigoVia = v_codigo_via) THEN
        RAISE EXCEPTION 'RR-B-05: la vía «%» debe tener al menos un tramo registrado en TRAMO.', v_codigo_via;
    END IF;

    RETURN NULL;
END;
$function$;
COMMENT ON FUNCTION public.fn_rrb05_via_tiene_tramo() IS 'RR-B-05 (a): toda VIA tiene al menos un TRAMO · Autoría: Aaron Rojas';

DROP TRIGGER IF EXISTS trg_rrb05_via_insert ON public.via;
CREATE CONSTRAINT TRIGGER trg_rrb05_via_insert
    AFTER INSERT ON public.via
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION fn_rrb05_via_tiene_tramo();

DROP TRIGGER IF EXISTS trg_rrb05_tramo_via_mod ON public.tramo;
CREATE CONSTRAINT TRIGGER trg_rrb05_tramo_via_mod
    AFTER DELETE OR UPDATE ON public.tramo
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION fn_rrb05_via_tiene_tramo();

-- (b) Todo TRAMO tiene al menos un modo permitido en TRAMO_MODO_PERMITIDO
CREATE OR REPLACE FUNCTION public.fn_rrb05_tramo_tiene_modo()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
    v_codigo_via   VARCHAR(20);
    v_numero_tramo INTEGER;
BEGIN
    IF TG_TABLE_NAME = 'tramo' THEN
        v_codigo_via   := NEW.CodigoVia;
        v_numero_tramo := NEW.NumeroTramo;
    ELSE
        IF TG_OP = 'UPDATE' AND NEW.CodigoVia = OLD.CodigoVia AND NEW.NumeroTramo = OLD.NumeroTramo THEN
            RETURN NULL;
        END IF;
        v_codigo_via   := OLD.CodigoVia;
        v_numero_tramo := OLD.NumeroTramo;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM TRAMO
        WHERE CodigoVia = v_codigo_via AND NumeroTramo = v_numero_tramo
    ) THEN
        RETURN NULL;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM TRAMO_MODO_PERMITIDO
        WHERE CodigoVia = v_codigo_via AND NumeroTramo = v_numero_tramo
    ) THEN
        RAISE EXCEPTION 'RR-B-05: el tramo %-#% debe tener al menos un modo en TRAMO_MODO_PERMITIDO.',
            v_codigo_via, v_numero_tramo;
    END IF;

    RETURN NULL;
END;
$function$;
COMMENT ON FUNCTION public.fn_rrb05_tramo_tiene_modo() IS 'RR-B-05 (b): todo TRAMO tiene al menos un modo permitido · Autoría: Aaron Rojas';

DROP TRIGGER IF EXISTS trg_rrb05_tramo_insert ON public.tramo;
CREATE CONSTRAINT TRIGGER trg_rrb05_tramo_insert
    AFTER INSERT ON public.tramo
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION fn_rrb05_tramo_tiene_modo();

DROP TRIGGER IF EXISTS trg_rrb05_modo_tramo_mod ON public.tramo_modo_permitido;
CREATE CONSTRAINT TRIGGER trg_rrb05_modo_tramo_mod
    AFTER DELETE OR UPDATE ON public.tramo_modo_permitido
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION fn_rrb05_tramo_tiene_modo();

-- (c) Toda PARADA está asociada al menos a un tramo en ASOCIADA_A
CREATE OR REPLACE FUNCTION public.fn_rrb05_parada_tiene_tramo()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
    v_codigo_parada VARCHAR(20);
BEGIN
    IF TG_TABLE_NAME = 'parada' THEN
        v_codigo_parada := NEW.CodigoParada;
    ELSE
        IF TG_OP = 'UPDATE' AND NEW.CodigoParada = OLD.CodigoParada THEN
            RETURN NULL;
        END IF;
        v_codigo_parada := OLD.CodigoParada;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM PARADA WHERE CodigoParada = v_codigo_parada) THEN
        RETURN NULL;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM ASOCIADA_A WHERE CodigoParada = v_codigo_parada) THEN
        RAISE EXCEPTION 'RR-B-05: la parada «%» debe estar asociada al menos a un tramo en ASOCIADA_A.', v_codigo_parada;
    END IF;

    RETURN NULL;
END;
$function$;
COMMENT ON FUNCTION public.fn_rrb05_parada_tiene_tramo() IS 'RR-B-05 (c): toda PARADA está asociada al menos a un TRAMO · Autoría: Aaron Rojas';

DROP TRIGGER IF EXISTS trg_rrb05_parada_insert ON public.parada;
CREATE CONSTRAINT TRIGGER trg_rrb05_parada_insert
    AFTER INSERT ON public.parada
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION fn_rrb05_parada_tiene_tramo();

DROP TRIGGER IF EXISTS trg_rrb05_asociada_parada_mod ON public.asociada_a;
CREATE CONSTRAINT TRIGGER trg_rrb05_asociada_parada_mod
    AFTER DELETE OR UPDATE ON public.asociada_a
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION fn_rrb05_parada_tiene_tramo();

-- (d) Toda RUTA_DINAMICA tiene al menos una preferencia en RUTA_DINAMICA_PREFERENCIA
CREATE OR REPLACE FUNCTION public.fn_rrb05_rutadinamica_tiene_preferencia()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
    v_estado    VARCHAR(80);
    v_municipio VARCHAR(80);
    v_ruta      VARCHAR(120);
BEGIN
    IF TG_TABLE_NAME = 'ruta_dinamica' THEN
        v_estado    := NEW.NombreEstado;
        v_municipio := NEW.NombreMunicipio;
        v_ruta      := NEW.NombreRuta;
    ELSE
        IF TG_OP = 'UPDATE'
           AND NEW.NombreEstado = OLD.NombreEstado
           AND NEW.NombreMunicipio = OLD.NombreMunicipio
           AND NEW.NombreRuta = OLD.NombreRuta THEN
            RETURN NULL;
        END IF;
        v_estado    := OLD.NombreEstado;
        v_municipio := OLD.NombreMunicipio;
        v_ruta      := OLD.NombreRuta;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM RUTA_DINAMICA
        WHERE NombreEstado = v_estado AND NombreMunicipio = v_municipio AND NombreRuta = v_ruta
    ) THEN
        RETURN NULL;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM RUTA_DINAMICA_PREFERENCIA
        WHERE NombreEstado = v_estado AND NombreMunicipio = v_municipio AND NombreRuta = v_ruta
    ) THEN
        RAISE EXCEPTION 'RR-B-05: la ruta dinámica «%» debe especificar al menos una preferencia en RUTA_DINAMICA_PREFERENCIA.', v_ruta;
    END IF;

    RETURN NULL;
END;
$function$;
COMMENT ON FUNCTION public.fn_rrb05_rutadinamica_tiene_preferencia() IS 'RR-B-05 (d): toda RUTA_DINAMICA tiene al menos una preferencia · Autoría: Aaron Rojas';

DROP TRIGGER IF EXISTS trg_rrb05_rutadinamica_insert ON public.ruta_dinamica;
CREATE CONSTRAINT TRIGGER trg_rrb05_rutadinamica_insert
    AFTER INSERT ON public.ruta_dinamica
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION fn_rrb05_rutadinamica_tiene_preferencia();

DROP TRIGGER IF EXISTS trg_rrb05_preferencia_mod ON public.ruta_dinamica_preferencia;
CREATE CONSTRAINT TRIGGER trg_rrb05_preferencia_mod
    AFTER DELETE OR UPDATE ON public.ruta_dinamica_preferencia
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION fn_rrb05_rutadinamica_tiene_preferencia();

-- ---------------------------------------------------------------------------
-- 3.7 (RR-B-09 · RE-25) La primera etapa (si es hito) pertenece al origen de la ruta
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_rrb09_origen_ruta()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
    IF NEW.NumeroOrden = 1 AND NEW.NombreHito IS NOT NULL THEN
        IF NEW.EstadoHito <> NEW.NombreEstado OR NEW.MunicipioHito <> NEW.NombreMunicipio THEN
            RAISE EXCEPTION 'RR-B-09: la primera etapa de la ruta «%» (origen %, %) no puede ser un hito de %, %.',
                NEW.NombreRuta, NEW.NombreEstado, NEW.NombreMunicipio, NEW.EstadoHito, NEW.MunicipioHito;
        END IF;
    END IF;
    RETURN NEW;
END;
$function$;
COMMENT ON FUNCTION public.fn_rrb09_origen_ruta() IS 'RR-B-09 (RE-25): etapa 1 hito coincide con estado y municipio de origen · Autoría: Aaron Rojas';

DROP TRIGGER IF EXISTS trg_rrb09_etapa_origen ON public.etapa;
CREATE TRIGGER trg_rrb09_etapa_origen
    BEFORE INSERT OR UPDATE ON public.etapa
    FOR EACH ROW EXECUTE FUNCTION fn_rrb09_origen_ruta();

-- ---------------------------------------------------------------------------
-- 3.8 (RR-B-14 a · RE-23) Parada activa con al menos un tramo sin cierre total
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_rrb14_parada_activa_transitable()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
    v_codigo_parada VARCHAR(20);
    v_estado_parada VARCHAR(30);
BEGIN
    IF TG_TABLE_NAME = 'parada' THEN
        IF TG_OP = 'UPDATE' AND NEW.EstadoOperativo = OLD.EstadoOperativo THEN
            RETURN NULL;
        END IF;
        v_codigo_parada := NEW.CodigoParada;
    ELSE
        v_codigo_parada := OLD.CodigoParada;
    END IF;

    SELECT EstadoOperativo INTO v_estado_parada
    FROM PARADA
    WHERE CodigoParada = v_codigo_parada;

    IF NOT FOUND OR v_estado_parada <> 'activa' THEN
        RETURN NULL;
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM ASOCIADA_A a
        JOIN TRAMO t ON t.CodigoVia = a.CodigoVia AND t.NumeroTramo = a.NumeroTramo
        WHERE a.CodigoParada = v_codigo_parada
          AND t.EstadoOperativo <> 'cierre total'
    ) THEN
        RAISE EXCEPTION 'RR-B-14: la parada activa «%» debe tener al menos un tramo asociado que no esté en cierre total.',
            v_codigo_parada;
    END IF;

    RETURN NULL;
END;
$function$;
COMMENT ON FUNCTION public.fn_rrb14_parada_activa_transitable() IS 'RR-B-14 (a) (RE-23): parada activa con al menos un tramo sin cierre total · Autoría: Aaron Rojas';

DROP TRIGGER IF EXISTS trg_rrb14_parada ON public.parada;
CREATE CONSTRAINT TRIGGER trg_rrb14_parada
    AFTER INSERT OR UPDATE ON public.parada
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION fn_rrb14_parada_activa_transitable();

DROP TRIGGER IF EXISTS trg_rrb14_asociada_a ON public.asociada_a;
CREATE CONSTRAINT TRIGGER trg_rrb14_asociada_a
    AFTER DELETE OR UPDATE ON public.asociada_a
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION fn_rrb14_parada_activa_transitable();

-- ---------------------------------------------------------------------------
-- 3.9 (VA-B-01) Notificaciones integrales del ciclo de incidencias
-- · Reporte preliminar (visitante o guía):
--     1) Acuse al reportante (visitante o guía) confirmando que está siendo
--        verificada por un funcionario.
--     2) Alerta a todos los funcionarios y a todas las instituciones.
-- · Reporte directo de funcionario (nace 'activo' / verificado):
--     1) Confirmación al funcionario reportante.
--     2) Alerta al resto de los funcionarios y a todas las instituciones.
-- · Verificación de reporte preliminar ('preliminar' -> 'activo'):
--     1) Notificación al reportante (visitante o guía) de que fue verificada.
--     2) Notificación a todos los funcionarios y a todas las instituciones.
-- Conserva el cierre y reapertura automática de tramos ante severidad 'crítico'.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_impacto_y_notificacion_incidencia()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path = public, extensions
AS $function$
DECLARE
    v_otras_criticas INT;
    v_tipo           VARCHAR(30);
    v_objeto_corto   TEXT;
    v_objeto_texto   TEXT;
    v_tipo_rep       VARCHAR;
    v_rol_rep_etq    TEXT;
    v_nombre_rep     TEXT;
    v_gestor_id      INTEGER;
    v_gestor_nombre  TEXT;
    v_gestor_texto   TEXT;
    v_titulo         VARCHAR(120);
    v_mensaje        TEXT;
BEGIN
    -- A) Actualización de EstadoOperativo en TRAMO si la incidencia es crítica
    IF NEW.CodigoVia IS NOT NULL AND NEW.NumeroTramo IS NOT NULL THEN
        IF NEW.Estatus = 'activo' AND NEW.Severidad = 'crítico' THEN
            UPDATE TRAMO
            SET EstadoOperativo = 'cierre total'
            WHERE CodigoVia = NEW.CodigoVia AND NumeroTramo = NEW.NumeroTramo;
        ELSIF NEW.Estatus = 'resuelto' THEN
            SELECT COUNT(*) INTO v_otras_criticas
            FROM INCIDENCIA
            WHERE CodigoVia = NEW.CodigoVia
              AND NumeroTramo = NEW.NumeroTramo
              AND Estatus = 'activo'
              AND Severidad = 'crítico'
              AND NumeroReporte <> NEW.NumeroReporte;

            IF v_otras_criticas = 0 THEN
                UPDATE TRAMO
                SET EstadoOperativo = 'habilitado'
                WHERE CodigoVia = NEW.CodigoVia AND NumeroTramo = NEW.NumeroTramo;
            END IF;
        END IF;
    END IF;

    -- Solo emitimos notificaciones en creación o al verificarse/activarse la incidencia
    IF NOT (
        (TG_OP = 'INSERT' AND NEW.Estatus IN ('preliminar', 'activo'))
        OR (TG_OP = 'UPDATE' AND NEW.Estatus = 'activo' AND OLD.Estatus <> 'activo')
    ) THEN
        RETURN NEW;
    END IF;

    -- Preparar tipo de notificación y descripción del objeto afectado
    IF NEW.NombreHito IS NOT NULL THEN
        v_tipo         := 'hito_cerrado';
        v_objeto_corto := NEW.NombreHito;
        v_objeto_texto := 'el hito «' || NEW.NombreHito || '»';
    ELSE
        v_tipo         := 'obstáculo_ruta';
        v_objeto_corto := 'vía ' || NEW.CodigoVia || ' (Tramo ' || NEW.NumeroTramo || ')';
        v_objeto_texto := 'la vía ' || NEW.CodigoVia || ' (Tramo ' || NEW.NumeroTramo || ')';
    END IF;

    -- Resolver rol y nombre del reportante directamente desde tablas base (sin depender de 06a)
    v_tipo_rep := CASE
        WHEN EXISTS (SELECT 1 FROM visitante   WHERE IdUsuario = NEW.IdUsuarioReporta) THEN 'visitante'
        WHEN EXISTS (SELECT 1 FROM guia        WHERE IdUsuario = NEW.IdUsuarioReporta) THEN 'guia'
        WHEN EXISTS (SELECT 1 FROM funcionario WHERE IdUsuario = NEW.IdUsuarioReporta) THEN 'funcionario'
        ELSE 'usuario'
    END;

    v_rol_rep_etq := CASE v_tipo_rep
        WHEN 'guia'        THEN 'guía'
        WHEN 'visitante'   THEN 'visitante'
        WHEN 'funcionario' THEN 'funcionario'
        ELSE 'usuario'
    END;

    v_nombre_rep := COALESCE(
        (SELECT Nombres || ' ' || Apellidos FROM visitante   WHERE IdUsuario = NEW.IdUsuarioReporta),
        (SELECT Nombres || ' ' || Apellidos FROM guia        WHERE IdUsuario = NEW.IdUsuarioReporta),
        (SELECT Nombres || ' ' || Apellidos FROM funcionario WHERE IdUsuario = NEW.IdUsuarioReporta),
        'Usuario #' || NEW.IdUsuarioReporta
    );

    -- B) Reporte preliminar registrado por un visitante o guía
    IF TG_OP = 'INSERT' AND NEW.Estatus = 'preliminar' THEN
        -- B.1) Acuse al reportante (visitante o guía): en proceso de verificación
        v_titulo  := left('Reporte #' || NEW.NumeroReporte || ' en verificación: ' || v_objeto_corto, 120);
        v_mensaje := 'Tu reporte #' || NEW.NumeroReporte || ' sobre ' || v_objeto_texto
            || ' (severidad ' || NEW.Severidad
            || ') fue recibido y está siendo verificado por un funcionario. Detalle: '
            || NEW.Narrativa;

        INSERT INTO NOTIFICACION (Titulo, Mensaje, TipoNotificacion, IdUsuario)
        VALUES (v_titulo, v_mensaje, v_tipo, NEW.IdUsuarioReporta);

        -- B.2) Alerta a todos los funcionarios sobre el nuevo reporte por verificar
        v_titulo  := left('Nuevo reporte #' || NEW.NumeroReporte || ' por verificar: ' || v_objeto_corto, 120);
        v_mensaje := 'El ' || v_rol_rep_etq || ' ' || v_nombre_rep
            || ' reportó la incidencia #' || NEW.NumeroReporte || ' [' || NEW.Severidad
            || '] sobre ' || v_objeto_texto || ' (pendiente de verificación). Detalle: '
            || NEW.Narrativa;

        INSERT INTO NOTIFICACION (Titulo, Mensaje, TipoNotificacion, IdUsuario)
        SELECT v_titulo, v_mensaje, v_tipo, f.IdUsuario
          FROM funcionario f
         WHERE f.IdUsuario <> NEW.IdUsuarioReporta;

        -- B.3) Alerta a todas las instituciones sobre el nuevo reporte registrado
        v_mensaje := 'El ' || v_rol_rep_etq || ' ' || v_nombre_rep
            || ' reportó la incidencia #' || NEW.NumeroReporte || ' [' || NEW.Severidad
            || '] sobre ' || v_objeto_texto || ' (pendiente de verificación por un funcionario). Detalle: '
            || NEW.Narrativa;

        INSERT INTO NOTIFICACION (Titulo, Mensaje, TipoNotificacion, IdUsuario)
        SELECT v_titulo, v_mensaje, v_tipo, i.IdUsuario
          FROM institucion i
         WHERE i.IdUsuario <> NEW.IdUsuarioReporta;

    -- C) Reporte directo de un funcionario (nace 'activo' / verificado en el acto)
    ELSIF TG_OP = 'INSERT' AND NEW.Estatus = 'activo' THEN
        -- C.1) Confirmación al funcionario reportante
        v_titulo  := left('Incidencia #' || NEW.NumeroReporte || ' registrada y verificada: ' || v_objeto_corto, 120);
        v_mensaje := 'Reportaste y verificaste la incidencia #' || NEW.NumeroReporte || ' [' || NEW.Severidad
            || '] sobre ' || v_objeto_texto || '. Queda activa bajo tu gestión. Detalle: '
            || NEW.Narrativa;

        INSERT INTO NOTIFICACION (Titulo, Mensaje, TipoNotificacion, IdUsuario)
        VALUES (v_titulo, v_mensaje, v_tipo, NEW.IdUsuarioReporta);

        -- C.2) Notificación al resto de funcionarios y a todas las instituciones
        v_titulo  := left('Nueva incidencia #' || NEW.NumeroReporte || ' verificada: ' || v_objeto_corto, 120);
        v_mensaje := 'El ' || v_rol_rep_etq || ' ' || v_nombre_rep
            || ' reportó y verificó la incidencia #' || NEW.NumeroReporte || ' [' || NEW.Severidad
            || '] sobre ' || v_objeto_texto || '. Detalle: ' || NEW.Narrativa;

        INSERT INTO NOTIFICACION (Titulo, Mensaje, TipoNotificacion, IdUsuario)
        SELECT v_titulo, v_mensaje, v_tipo, dest.IdUsuario
          FROM (
              SELECT f.IdUsuario FROM funcionario f WHERE f.IdUsuario <> NEW.IdUsuarioReporta
              UNION
              SELECT i.IdUsuario FROM institucion i WHERE i.IdUsuario <> NEW.IdUsuarioReporta
          ) dest;

    -- D) Verificación / confirmación de un reporte preliminar ('preliminar' -> 'activo')
    ELSIF TG_OP = 'UPDATE' AND NEW.Estatus = 'activo' AND OLD.Estatus <> 'activo' THEN
        -- Identificar al funcionario verificador desde GESTIONA (o contexto de sesión si se confirmó vía Módulo C)
        SELECT f.IdUsuario, f.Nombres || ' ' || f.Apellidos
          INTO v_gestor_id, v_gestor_nombre
          FROM gestiona g
          JOIN funcionario f ON f.CedulaFuncionario = g.CedulaFuncionario
         WHERE g.NumeroReporte = NEW.NumeroReporte;

        IF v_gestor_id IS NULL THEN
            SELECT f.IdUsuario, f.Nombres || ' ' || f.Apellidos
              INTO v_gestor_id, v_gestor_nombre
              FROM funcionario f
             WHERE f.IdUsuario = NULLIF(current_setting('app.id_usuario', true), '')::INTEGER;
        END IF;

        v_gestor_texto := COALESCE(v_gestor_nombre, 'un funcionario');

        -- D.1) Notificación al reportante (visitante o guía) de que su incidencia fue verificada
        v_titulo  := left('Incidencia #' || NEW.NumeroReporte || ' verificada: ' || v_objeto_corto, 120);
        v_mensaje := 'Tu reporte #' || NEW.NumeroReporte || ' sobre ' || v_objeto_texto
            || ' fue verificado y activado por ' || v_gestor_texto
            || ' (severidad ' || NEW.Severidad || '). Detalle: ' || NEW.Narrativa;

        INSERT INTO NOTIFICACION (Titulo, Mensaje, TipoNotificacion, IdUsuario)
        VALUES (v_titulo, v_mensaje, v_tipo, NEW.IdUsuarioReporta);

        -- D.2) Notificación a todos los funcionarios y a todas las instituciones
        v_mensaje := 'La incidencia #' || NEW.NumeroReporte || ' [' || NEW.Severidad
            || '] sobre ' || v_objeto_texto || ' (reportada por ' || v_rol_rep_etq || ' ' || v_nombre_rep
            || ') fue verificada y activada por ' || v_gestor_texto || '. Detalle: ' || NEW.Narrativa;

        INSERT INTO NOTIFICACION (Titulo, Mensaje, TipoNotificacion, IdUsuario)
        SELECT v_titulo, v_mensaje, v_tipo, dest.IdUsuario
          FROM (
              SELECT f.IdUsuario FROM funcionario f WHERE f.IdUsuario <> NEW.IdUsuarioReporta
              UNION
              SELECT i.IdUsuario FROM institucion i WHERE i.IdUsuario <> NEW.IdUsuarioReporta
          ) dest;
    END IF;

    RETURN NEW;
END;
$function$;
COMMENT ON FUNCTION public.fn_impacto_y_notificacion_incidencia() IS 'VA-B-01: notificaciones a reportante (visitante/guía), funcionarios e instituciones al reportar y verificar + cierre de tramo crítico · Autoría: Aaron Rojas';
