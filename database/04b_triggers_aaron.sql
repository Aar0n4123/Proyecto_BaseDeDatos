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
-- PARTE 2 · Funciones y triggers del módulo B
-- Copiados SIN CAMBIOS desde Supabase el 30/11/2026 (pg_get_functiondef y
-- pg_get_triggerdef). Autoría: Aaron Rojas.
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
