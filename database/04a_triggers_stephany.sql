-- ============================================================================
-- RutasVenezuela · Segunda entrega · Grupo 5 · NRC 17392
-- 04a_triggers_stephany.sql — Módulo A: FK entre módulos y restricciones explícitas
-- Autoría: Stephany Trias
-- Requiere: 01, 02 y 03 ya ejecutados (las 46 tablas existen).
-- ============================================================================

-- ---------------------------------------------------------------------------
-- PARTE 1 · FK hacia los módulos B y C (ALTER TABLE)
-- ---------------------------------------------------------------------------

-- RECORRIDO → VISITANTE (REALIZA, identificante). RESTRICT y no CASCADE: REQ-C-02 D,
-- un visitante con recorridos no se elimina (se conserva el historial de la ruta).
ALTER TABLE recorrido
    ADD CONSTRAINT fk_recorrido_visitante FOREIGN KEY (TipoDocumento, NumeroDocumento)
        REFERENCES visitante (TipoDocumento, NumeroDocumento) ON UPDATE CASCADE ON DELETE RESTRICT;

-- RECORRIDO → RUTA (SIGUE, (1,1)). RESTRICT: REQ-B-03 D, una ruta con recorridos no se borra.
ALTER TABLE recorrido
    ADD CONSTRAINT fk_recorrido_ruta FOREIGN KEY (EstadoRuta, MunicipioRuta, NombreRuta)
        REFERENCES ruta (NombreEstado, NombreMunicipio, NombreRuta) ON UPDATE CASCADE ON DELETE RESTRICT;

-- VISITA → VISITANTE (REGISTRA, identificante). RESTRICT por REQ-C-02 D.
ALTER TABLE visita
    ADD CONSTRAINT fk_visita_visitante FOREIGN KEY (TipoDocumento, NumeroDocumento)
        REFERENCES visitante (TipoDocumento, NumeroDocumento) ON UPDATE CASCADE ON DELETE RESTRICT;

-- EVALUACION → VISITANTE (EMITE, (1,1)). RESTRICT por REQ-C-02 D.
ALTER TABLE evaluacion
    ADD CONSTRAINT fk_evaluacion_visitante FOREIGN KEY (TipoDocumento, NumeroDocumento)
        REFERENCES visitante (TipoDocumento, NumeroDocumento) ON UPDATE CASCADE ON DELETE RESTRICT;

-- EVALUACION → RUTA (EVALÚA_RUTA, (0,1)). MATCH FULL: la FK compuesta va completa o vacía.
ALTER TABLE evaluacion
    ADD CONSTRAINT fk_evaluacion_ruta FOREIGN KEY (EstadoRuta, MunicipioRuta, NombreRuta)
        REFERENCES ruta (NombreEstado, NombreMunicipio, NombreRuta)
        MATCH FULL ON UPDATE CASCADE ON DELETE RESTRICT;

-- ============================================================================
-- PARTE 2 · Triggers y funciones del módulo A
-- Autoría: Stephany Trias
-- Regla general: lo que se verifica en una sola fila ya está en CHECK (01);
-- aquí va lo que mira otras filas u otras tablas. Las participaciones mínimas
-- («al menos uno») usan triggers de restricción DIFERIDOS: se verifican al COMMIT,
-- así el padre y su primer hijo se pueden insertar en la misma transacción.
-- ============================================================================

-- ---------------------------------------------------------------------------
-- 2.1 RR-A-01 · Todo estado tiene al menos un municipio (COMPRENDE (1,N))
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rra01_estado_con_municipio()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE v_estado VARCHAR;
BEGIN
    -- En ESTADO se revisa la fila nueva; en MUNICIPIO, el estado que perdió un municipio.
    IF TG_TABLE_NAME = 'estado' THEN v_estado := NEW.NombreEstado;
    ELSE                             v_estado := OLD.NombreEstado; END IF;
    IF EXISTS (SELECT 1 FROM estado WHERE NombreEstado = v_estado)
       AND NOT EXISTS (SELECT 1 FROM municipio WHERE NombreEstado = v_estado) THEN
        RAISE EXCEPTION 'RR-A-01: el estado «%» debe tener al menos un municipio.', v_estado;
    END IF;
    RETURN NULL;
END;
$$;
COMMENT ON FUNCTION fn_rra01_estado_con_municipio() IS 'RR-A-01 · Autoría: Stephany Trias';
DROP TRIGGER IF EXISTS trg_rra01_estado ON estado;
CREATE CONSTRAINT TRIGGER trg_rra01_estado AFTER INSERT ON estado
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rra01_estado_con_municipio();
DROP TRIGGER IF EXISTS trg_rra01_municipio ON municipio;
CREATE CONSTRAINT TRIGGER trg_rra01_municipio AFTER DELETE OR UPDATE ON municipio
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rra01_estado_con_municipio();

-- ---------------------------------------------------------------------------
-- 2.2 RR-A-02 · Todo municipio tiene al menos una parroquia (CONTIENE (1,N))
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rra02_municipio_con_parroquia()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE v_estado VARCHAR; v_municipio VARCHAR;
BEGIN
    IF TG_TABLE_NAME = 'municipio' THEN v_estado := NEW.NombreEstado; v_municipio := NEW.NombreMunicipio;
    ELSE                                v_estado := OLD.NombreEstado; v_municipio := OLD.NombreMunicipio; END IF;
    IF EXISTS (SELECT 1 FROM municipio WHERE NombreEstado = v_estado AND NombreMunicipio = v_municipio)
       AND NOT EXISTS (SELECT 1 FROM parroquia WHERE NombreEstado = v_estado AND NombreMunicipio = v_municipio) THEN
        RAISE EXCEPTION 'RR-A-02: el municipio «%» (%) debe tener al menos una parroquia.', v_municipio, v_estado;
    END IF;
    RETURN NULL;
END;
$$;
COMMENT ON FUNCTION fn_rra02_municipio_con_parroquia() IS 'RR-A-02 · Autoría: Stephany Trias';
DROP TRIGGER IF EXISTS trg_rra02_municipio ON municipio;
CREATE CONSTRAINT TRIGGER trg_rra02_municipio AFTER INSERT ON municipio
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rra02_municipio_con_parroquia();
DROP TRIGGER IF EXISTS trg_rra02_parroquia ON parroquia;
CREATE CONSTRAINT TRIGGER trg_rra02_parroquia AFTER DELETE OR UPDATE ON parroquia
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rra02_municipio_con_parroquia();

-- ---------------------------------------------------------------------------
-- 2.3 RR-A-03 · Todo hito tiene al menos una categoría (CLASIFICA_HITO (1,N))
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rra03_hito_con_categoria()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE v_e VARCHAR; v_m VARCHAR; v_p VARCHAR; v_h VARCHAR;
BEGIN
    IF TG_TABLE_NAME = 'hito' THEN
        v_e := NEW.NombreEstado; v_m := NEW.NombreMunicipio; v_p := NEW.NombreParroquia; v_h := NEW.NombreHito;
    ELSE
        v_e := OLD.EstadoHito; v_m := OLD.MunicipioHito; v_p := OLD.ParroquiaHito; v_h := OLD.NombreHito;
    END IF;
    IF EXISTS (SELECT 1 FROM hito WHERE NombreEstado = v_e AND NombreMunicipio = v_m
                                    AND NombreParroquia = v_p AND NombreHito = v_h)
       AND NOT EXISTS (SELECT 1 FROM clasifica_hito WHERE EstadoHito = v_e AND MunicipioHito = v_m
                                                      AND ParroquiaHito = v_p AND NombreHito = v_h) THEN
        RAISE EXCEPTION 'RR-A-03: el hito «%» debe tener al menos una categoría.', v_h;
    END IF;
    RETURN NULL;
END;
$$;
COMMENT ON FUNCTION fn_rra03_hito_con_categoria() IS 'RR-A-03 · Autoría: Stephany Trias';
DROP TRIGGER IF EXISTS trg_rra03_hito ON hito;
CREATE CONSTRAINT TRIGGER trg_rra03_hito AFTER INSERT ON hito
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rra03_hito_con_categoria();
DROP TRIGGER IF EXISTS trg_rra03_clasifica ON clasifica_hito;
CREATE CONSTRAINT TRIGGER trg_rra03_clasifica AFTER DELETE OR UPDATE ON clasifica_hito
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rra03_hito_con_categoria();

-- ---------------------------------------------------------------------------
-- 2.4 RR-A-04 · Todo evento se celebra en al menos un hito (SE_CELEBRA_EN (1,N))
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rra04_evento_con_sede()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE v_codigo VARCHAR;
BEGIN
    IF TG_TABLE_NAME = 'evento' THEN v_codigo := NEW.CodigoEvento;
    ELSE                             v_codigo := OLD.CodigoEvento; END IF;
    IF EXISTS (SELECT 1 FROM evento WHERE CodigoEvento = v_codigo)
       AND NOT EXISTS (SELECT 1 FROM se_celebra_en WHERE CodigoEvento = v_codigo) THEN
        RAISE EXCEPTION 'RR-A-04: el evento % debe celebrarse en al menos un hito.', v_codigo;
    END IF;
    RETURN NULL;
END;
$$;
COMMENT ON FUNCTION fn_rra04_evento_con_sede() IS 'RR-A-04 · Autoría: Stephany Trias';
DROP TRIGGER IF EXISTS trg_rra04_evento ON evento;
CREATE CONSTRAINT TRIGGER trg_rra04_evento AFTER INSERT ON evento
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rra04_evento_con_sede();
DROP TRIGGER IF EXISTS trg_rra04_sede ON se_celebra_en;
CREATE CONSTRAINT TRIGGER trg_rra04_sede AFTER DELETE OR UPDATE ON se_celebra_en
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rra04_evento_con_sede();

-- ---------------------------------------------------------------------------
-- 2.5 RR-A-05 (RE-10) · Libre acceso ⟺ sin horarios de visita
-- Un hito de libre acceso no tiene horarios; uno que no lo es tiene al menos uno.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rra05_libre_acceso_horarios()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
    v_e VARCHAR; v_m VARCHAR; v_p VARCHAR; v_h VARCHAR;
    v_libre BOOLEAN; v_tiene BOOLEAN;
BEGIN
    IF TG_OP = 'DELETE' THEN
        v_e := OLD.NombreEstado; v_m := OLD.NombreMunicipio; v_p := OLD.NombreParroquia; v_h := OLD.NombreHito;
    ELSE
        v_e := NEW.NombreEstado; v_m := NEW.NombreMunicipio; v_p := NEW.NombreParroquia; v_h := NEW.NombreHito;
    END IF;
    SELECT LibreAcceso INTO v_libre FROM hito
    WHERE NombreEstado = v_e AND NombreMunicipio = v_m AND NombreParroquia = v_p AND NombreHito = v_h;
    IF NOT FOUND THEN
        RETURN NULL;   -- el hito se borró en la misma transacción
    END IF;
    v_tiene := EXISTS (SELECT 1 FROM hito_horario_visita
                       WHERE NombreEstado = v_e AND NombreMunicipio = v_m
                         AND NombreParroquia = v_p AND NombreHito = v_h);
    IF v_libre AND v_tiene THEN
        RAISE EXCEPTION 'RR-A-05: el hito «%» es de libre acceso y no puede tener horarios de visita.', v_h;
    ELSIF NOT v_libre AND NOT v_tiene THEN
        RAISE EXCEPTION 'RR-A-05: el hito «%» no es de libre acceso y debe tener al menos un horario de visita.', v_h;
    END IF;
    RETURN NULL;
END;
$$;
COMMENT ON FUNCTION fn_rra05_libre_acceso_horarios() IS 'RR-A-05 (RE-10) · Autoría: Stephany Trias';
DROP TRIGGER IF EXISTS trg_rra05_hito ON hito;
CREATE CONSTRAINT TRIGGER trg_rra05_hito AFTER INSERT OR UPDATE OF LibreAcceso ON hito
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rra05_libre_acceso_horarios();
DROP TRIGGER IF EXISTS trg_rra05_horario ON hito_horario_visita;
CREATE CONSTRAINT TRIGGER trg_rra05_horario AFTER INSERT OR DELETE OR UPDATE ON hito_horario_visita
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rra05_libre_acceso_horarios();

-- ---------------------------------------------------------------------------
-- 2.6 Número correlativo de los anclajes (S-15, REQ-A-07)
-- Si no se indica el número, se asigna el siguiente dentro de su hito.
-- (Un BEFORE INSERT corre antes de verificar el NOT NULL, por eso puede completarlo.)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_anclaje_numero_correlativo()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.NumeroAnclaje IS NULL THEN
        SELECT coalesce(max(NumeroAnclaje), 0) + 1 INTO NEW.NumeroAnclaje
        FROM anclaje_ra
        WHERE NombreEstado = NEW.NombreEstado AND NombreMunicipio = NEW.NombreMunicipio
          AND NombreParroquia = NEW.NombreParroquia AND NombreHito = NEW.NombreHito;
    END IF;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION fn_anclaje_numero_correlativo() IS 'S-15 / REQ-A-07 · Autoría: Stephany Trias';
DROP TRIGGER IF EXISTS trg_anclaje_numero ON anclaje_ra;
CREATE TRIGGER trg_anclaje_numero BEFORE INSERT ON anclaje_ra
    FOR EACH ROW EXECUTE FUNCTION fn_anclaje_numero_correlativo();

-- ---------------------------------------------------------------------------
-- 2.7 Ciclo de vida del recorrido (REQ-A-08)
--   · Solo se pasa de «en curso» a «completado» o «abandonado»; un recorrido
--     terminado no vuelve atrás ni cambia de datos.
--   · Solo se borra un recorrido «en curso» (creado por error); los terminados
--     respaldan evaluaciones y reportes.
-- (Que el fin exista solo si terminó y sea posterior al inicio lo garantiza el CHECK RR-A-10.)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_recorrido_ciclo()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        IF OLD.Estatus <> 'en curso' THEN
            RAISE EXCEPTION 'REQ-A-08: un recorrido «%» no se elimina; se conserva como historial.', OLD.Estatus;
        END IF;
        RETURN OLD;
    END IF;
    IF OLD.Estatus <> 'en curso' THEN
        RAISE EXCEPTION 'REQ-A-08: el recorrido ya está «%» y no puede modificarse.', OLD.Estatus;
    END IF;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION fn_recorrido_ciclo() IS 'REQ-A-08 · Autoría: Stephany Trias';
DROP TRIGGER IF EXISTS trg_recorrido_ciclo ON recorrido;
CREATE TRIGGER trg_recorrido_ciclo BEFORE UPDATE OR DELETE ON recorrido
    FOR EACH ROW EXECUTE FUNCTION fn_recorrido_ciclo();

-- ---------------------------------------------------------------------------
-- 2.8 RR-A-08 (RE-06) · Solo se evalúa lo que se recorrió o se visitó
-- Ruta: el mismo visitante tiene un recorrido COMPLETADO de esa ruta, terminado
-- en una fecha anterior o igual a la de emisión. Hito: tiene una visita a ese
-- hito en una fecha anterior o igual a la de emisión.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rra08_evaluacion_verificada()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.NombreRuta IS NOT NULL THEN
        IF NOT EXISTS (
            SELECT 1 FROM recorrido r
            WHERE r.TipoDocumento = NEW.TipoDocumento AND r.NumeroDocumento = NEW.NumeroDocumento
              AND r.EstadoRuta = NEW.EstadoRuta AND r.MunicipioRuta = NEW.MunicipioRuta
              AND r.NombreRuta = NEW.NombreRuta
              AND r.Estatus = 'completado' AND r.FechaHoraFin::date <= NEW.FechaEmision) THEN
            RAISE EXCEPTION 'RR-A-08: el visitante no ha completado la ruta «%» antes del %; no puede evaluarla.',
                NEW.NombreRuta, NEW.FechaEmision;
        END IF;
    ELSE
        IF NOT EXISTS (
            SELECT 1 FROM visita w
            WHERE w.TipoDocumento = NEW.TipoDocumento AND w.NumeroDocumento = NEW.NumeroDocumento
              AND w.EstadoHito = NEW.EstadoHito AND w.MunicipioHito = NEW.MunicipioHito
              AND w.ParroquiaHito = NEW.ParroquiaHito AND w.NombreHito = NEW.NombreHito
              AND w.FechaHora::date <= NEW.FechaEmision) THEN
            RAISE EXCEPTION 'RR-A-08: el visitante no registró una visita a «%» antes del %; no puede evaluarlo.',
                NEW.NombreHito, NEW.FechaEmision;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION fn_rra08_evaluacion_verificada() IS 'RR-A-08 (RE-06) · Autoría: Stephany Trias';
DROP TRIGGER IF EXISTS trg_rra08_evaluacion ON evaluacion;
CREATE TRIGGER trg_rra08_evaluacion BEFORE INSERT OR UPDATE ON evaluacion
    FOR EACH ROW EXECUTE FUNCTION fn_rra08_evaluacion_verificada();

-- ---------------------------------------------------------------------------
-- 2.9 Visitas (REQ-A-09): no se modifican (son un hecho histórico) y no se borran
-- si respaldan una evaluación de ese visitante sobre ese hito (protege RR-A-08).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_visita_proteger()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'UPDATE' THEN
        -- Se permite solo la propagación de nombres (ON UPDATE CASCADE) que no cambia el hecho.
        IF NEW.FechaHora IS DISTINCT FROM OLD.FechaHora THEN
            RAISE EXCEPTION 'REQ-A-09: una visita no se modifica; si se registró mal, se elimina y se vuelve a registrar.';
        END IF;
        RETURN NEW;
    END IF;
    -- DELETE: ¿queda alguna evaluación de este visitante sobre este hito sin otra visita que la respalde?
    IF EXISTS (
        SELECT 1 FROM evaluacion v
        WHERE v.TipoDocumento = OLD.TipoDocumento AND v.NumeroDocumento = OLD.NumeroDocumento
          AND v.EstadoHito = OLD.EstadoHito AND v.MunicipioHito = OLD.MunicipioHito
          AND v.ParroquiaHito = OLD.ParroquiaHito AND v.NombreHito = OLD.NombreHito
          AND v.FechaEmision >= OLD.FechaHora::date
          AND NOT EXISTS (
              SELECT 1 FROM visita w
              WHERE w.TipoDocumento = OLD.TipoDocumento AND w.NumeroDocumento = OLD.NumeroDocumento
                AND w.EstadoHito = OLD.EstadoHito AND w.MunicipioHito = OLD.MunicipioHito
                AND w.ParroquiaHito = OLD.ParroquiaHito AND w.NombreHito = OLD.NombreHito
                AND w.FechaHora <> OLD.FechaHora
                AND w.FechaHora::date <= v.FechaEmision)) THEN
        RAISE EXCEPTION 'REQ-A-09: esta visita respalda una evaluación de «%» y no puede eliminarse.', OLD.NombreHito;
    END IF;
    RETURN OLD;
END;
$$;
COMMENT ON FUNCTION fn_visita_proteger() IS 'REQ-A-09 · Autoría: Stephany Trias';
DROP TRIGGER IF EXISTS trg_visita_proteger ON visita;
CREATE TRIGGER trg_visita_proteger BEFORE UPDATE OR DELETE ON visita
    FOR EACH ROW EXECUTE FUNCTION fn_visita_proteger();

-- ---------------------------------------------------------------------------
-- 2.10 VA-A-01 · Avisos de hitos cerrados o en restauración
-- Cuando un hito deja de estar «disponible», se notifica a los visitantes que
-- tienen un recorrido EN CURSO de una ruta que lo incluye y a los creadores de
-- rutas dinámicas con ese hito, indicando las etapas afectadas.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_vaa01_aviso_hito_no_disponible()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF OLD.EstadoOperativo = 'disponible' AND NEW.EstadoOperativo <> 'disponible' THEN
        INSERT INTO notificacion (Titulo, Mensaje, TipoNotificacion, IdUsuario)
        SELECT 'Hito no disponible: ' || NEW.NombreHito,
               'El hito «' || NEW.NombreHito || '» pasó a «' || NEW.EstadoOperativo || '». En la ruta «'
               || a.NombreRuta || '» afecta a la(s) etapa(s) ' || a.etapas || '. Puedes saltarla(s) o cambiar la ruta.',
               'hito_cerrado', a.IdUsuario
        FROM (
            SELECT v.IdUsuario, e.NombreRuta,
                   string_agg(DISTINCT e.NumeroOrden::text, ', ') AS etapas
            FROM etapa e
            JOIN (
                -- visitantes con un recorrido en curso de la ruta
                SELECT r.TipoDocumento, r.NumeroDocumento, r.EstadoRuta, r.MunicipioRuta, r.NombreRuta
                FROM recorrido r WHERE r.Estatus = 'en curso'
                UNION
                -- creadores de rutas dinámicas
                SELECT d.TipoDocumento, d.NumeroDocumento, d.NombreEstado, d.NombreMunicipio, d.NombreRuta
                FROM ruta_dinamica d
            ) x ON x.EstadoRuta = e.NombreEstado AND x.MunicipioRuta = e.NombreMunicipio AND x.NombreRuta = e.NombreRuta
            JOIN visitante v ON v.TipoDocumento = x.TipoDocumento AND v.NumeroDocumento = x.NumeroDocumento
            WHERE e.EstadoHito = NEW.NombreEstado AND e.MunicipioHito = NEW.NombreMunicipio
              AND e.ParroquiaHito = NEW.NombreParroquia AND e.NombreHito = NEW.NombreHito
            GROUP BY v.IdUsuario, e.NombreRuta
        ) a;
    END IF;
    RETURN NULL;
END;
$$;
COMMENT ON FUNCTION fn_vaa01_aviso_hito_no_disponible() IS 'VA-A-01 · Autoría: Stephany Trias';
DROP TRIGGER IF EXISTS trg_vaa01_hito ON hito;
CREATE TRIGGER trg_vaa01_hito AFTER UPDATE OF EstadoOperativo ON hito
    FOR EACH ROW EXECUTE FUNCTION fn_vaa01_aviso_hito_no_disponible();
