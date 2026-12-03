-- ============================================================================
-- RutasVenezuela · Segunda entrega · Grupo 5 · NRC 17392
-- 04c_triggers_nadibeth.sql — Módulo C: FK entre módulos y restricciones explícitas
-- Autoría: Nadibeth Buiz
-- Requiere: 01, 02 y 03 ya ejecutados (las 46 tablas existen).
-- ============================================================================

-- ---------------------------------------------------------------------------
-- PARTE 1 · FK hacia los módulos A y B (ALTER TABLE)
-- ---------------------------------------------------------------------------

-- GUIA → MUNICIPIO (ASIGNADO_A, (1,1)). RESTRICT: REQ-A-02 D, un municipio con guías
-- asignados no se elimina.
ALTER TABLE guia
    ADD CONSTRAINT fk_guia_municipio FOREIGN KEY (EstadoZona, MunicipioZona)
        REFERENCES municipio (NombreEstado, NombreMunicipio) ON UPDATE CASCADE ON DELETE RESTRICT;

-- ADSCRITO_A → RUTA. RESTRICT: REQ-B-03 D, una ruta con guías adscritos no se borra.
ALTER TABLE adscrito_a
    ADD CONSTRAINT fk_adscrito_ruta FOREIGN KEY (EstadoRuta, MunicipioRuta, NombreRuta)
        REFERENCES ruta (NombreEstado, NombreMunicipio, NombreRuta) ON UPDATE CASCADE ON DELETE RESTRICT;

-- EXPERIENCIA → RUTA (TRANSCURRE_EN, (1,1)). RESTRICT: REQ-B-03 D.
ALTER TABLE experiencia
    ADD CONSTRAINT fk_experiencia_ruta FOREIGN KEY (EstadoRuta, MunicipioRuta, NombreRuta)
        REFERENCES ruta (NombreEstado, NombreMunicipio, NombreRuta) ON UPDATE CASCADE ON DELETE RESTRICT;

-- INCLUYE_HITO → HITO. RESTRICT: REQ-A-04 D, un hito incluido en experiencias no se borra.
ALTER TABLE incluye_hito
    ADD CONSTRAINT fk_incluyehito_hito FOREIGN KEY (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito)
        REFERENCES hito (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito)
        ON UPDATE CASCADE ON DELETE RESTRICT;

-- CREDENCIAL → HITO (DA_ACCESO, (0,1)). MATCH FULL: completa o vacía. RESTRICT: REQ-A-04 D.
ALTER TABLE credencial
    ADD CONSTRAINT fk_credencial_hito FOREIGN KEY (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito)
        REFERENCES hito (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito)
        MATCH FULL ON UPDATE CASCADE ON DELETE RESTRICT;

-- ---------------------------------------------------------------------------
-- PARTE 2 · Triggers, funciones y procedimientos del módulo C (RR-C-01 a RR-C-13)
-- Se completa en la Fase 4.
-- ---------------------------------------------------------------------------

-- ============================================================================
-- PARTE 2 · Funciones, triggers y procedimientos del módulo C
-- Autoría: Nadibeth Buiz
-- Regla general: lo que se verifica en una sola fila ya está en CHECK (03);
-- aquí va lo que mira otras filas u otras tablas. Las participaciones mínimas
-- («al menos uno») usan triggers de restricción DIFERIDOS: se verifican al COMMIT,
-- así el padre y su primer hijo se pueden insertar en la misma transacción.
-- ============================================================================

-- ---------------------------------------------------------------------------
-- 2.1 Utilidades
-- ---------------------------------------------------------------------------

-- Día de la semana en español, con los mismos valores del dominio RD-21.
CREATE OR REPLACE FUNCTION fn_dia_semana(p_momento TIMESTAMP)
RETURNS VARCHAR LANGUAGE sql IMMUTABLE AS $$
    SELECT (ARRAY['lunes','martes','miércoles','jueves','viernes','sábado','domingo'])
           [EXTRACT(ISODOW FROM p_momento)::INT];
$$;
COMMENT ON FUNCTION fn_dia_semana(TIMESTAMP) IS 'Día de la semana en español (RD-21) · Autoría: Nadibeth Buiz';

-- Tipo de actor dueño de una cuenta (la categoría USUARIO tiene cinco superclases).
CREATE OR REPLACE FUNCTION fn_tipo_actor(p_idusuario INTEGER)
RETURNS VARCHAR LANGUAGE sql STABLE AS $$
    SELECT CASE
        WHEN EXISTS (SELECT 1 FROM visitante   WHERE IdUsuario = p_idusuario) THEN 'visitante'
        WHEN EXISTS (SELECT 1 FROM guia        WHERE IdUsuario = p_idusuario) THEN 'guia'
        WHEN EXISTS (SELECT 1 FROM comercio    WHERE IdUsuario = p_idusuario) THEN 'comercio'
        WHEN EXISTS (SELECT 1 FROM institucion WHERE IdUsuario = p_idusuario) THEN 'institucion'
        WHEN EXISTS (SELECT 1 FROM funcionario WHERE IdUsuario = p_idusuario) THEN 'funcionario'
    END;
$$;
COMMENT ON FUNCTION fn_tipo_actor(INTEGER) IS 'Tipo de actor de una cuenta de USUARIO · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- 2.2 Cuentas y autenticación (REQ-C-01; capa 1 del diseño de seguridad)
-- La contraseña se guarda con bcrypt y se verifica DENTRO de la base:
-- la aplicación nunca compara claves.
-- ---------------------------------------------------------------------------

-- Crea la cuenta con la clave cifrada. Debe llamarse en la MISMA transacción en
-- que se inserta el actor, porque RR-C-01 exige que toda cuenta tenga un actor.
CREATE OR REPLACE FUNCTION fn_crear_usuario(p_clave TEXT)
RETURNS INTEGER LANGUAGE plpgsql AS $$
DECLARE v_id INTEGER;
BEGIN
    IF p_clave IS NULL OR length(p_clave) < 8 THEN
        RAISE EXCEPTION 'La contraseña debe tener al menos 8 caracteres.';
    END IF;
    INSERT INTO usuario (Contrasena)
    VALUES (extensions.crypt(p_clave, extensions.gen_salt('bf')))
    RETURNING IdUsuario INTO v_id;
    RETURN v_id;
END;
$$;
COMMENT ON FUNCTION fn_crear_usuario(TEXT) IS 'Crea una cuenta con contraseña bcrypt (REQ-C-01) · Autoría: Nadibeth Buiz';

-- Inicio de sesión con el identificador natural del actor (enunciado: «cada actor
-- se autenticará mediante la combinación de su identificador y una contraseña»).
--   visitante   → p_id1 = TipoDocumento, p_id2 = NumeroDocumento
--   guia        → p_id1 = NumeroRTN,     p_id2 = CodigoLicencia
--   comercio    → p_id1 = RIF
--   institucion → p_id1 = RIF
--   funcionario → p_id1 = cédula
-- Devuelve el IdUsuario si la clave es correcta; NULL en cualquier otro caso
-- (no revela si falló el identificador o la clave).
CREATE OR REPLACE FUNCTION fn_autenticar(p_tipo_actor TEXT, p_clave TEXT,
                                         p_id1 TEXT, p_id2 TEXT DEFAULT NULL)
RETURNS INTEGER LANGUAGE plpgsql STABLE AS $$
DECLARE v_id INTEGER;
BEGIN
    v_id := CASE lower(p_tipo_actor)
        WHEN 'visitante'   THEN (SELECT IdUsuario FROM visitante   WHERE TipoDocumento = p_id1 AND NumeroDocumento = p_id2)
        WHEN 'guia'        THEN (SELECT IdUsuario FROM guia        WHERE NumeroRTN = p_id1 AND CodigoLicencia = p_id2)
        WHEN 'comercio'    THEN (SELECT IdUsuario FROM comercio    WHERE RIFComercio = p_id1)
        WHEN 'institucion' THEN (SELECT IdUsuario FROM institucion WHERE RIFInstitucion = p_id1)
        WHEN 'funcionario' THEN (SELECT IdUsuario FROM funcionario WHERE CedulaFuncionario = p_id1)
    END;
    IF v_id IS NULL THEN
        RETURN NULL;
    END IF;
    IF EXISTS (SELECT 1 FROM usuario
               WHERE IdUsuario = v_id
                 AND Contrasena = extensions.crypt(p_clave, Contrasena)) THEN
        RETURN v_id;
    END IF;
    RETURN NULL;
END;
$$;
COMMENT ON FUNCTION fn_autenticar(TEXT, TEXT, TEXT, TEXT) IS 'Verifica identificador + contraseña con bcrypt (REQ-C-01) · Autoría: Nadibeth Buiz';

-- Cambio de contraseña (REQ-C-01 U): exige la clave actual.
CREATE OR REPLACE FUNCTION fn_cambiar_clave(p_idusuario INTEGER, p_clave_actual TEXT, p_clave_nueva TEXT)
RETURNS VOID LANGUAGE plpgsql AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM usuario WHERE IdUsuario = p_idusuario
                   AND Contrasena = extensions.crypt(p_clave_actual, Contrasena)) THEN
        RAISE EXCEPTION 'La contraseña actual no es correcta.';
    END IF;
    IF p_clave_nueva IS NULL OR length(p_clave_nueva) < 8 THEN
        RAISE EXCEPTION 'La contraseña nueva debe tener al menos 8 caracteres.';
    END IF;
    UPDATE usuario SET Contrasena = extensions.crypt(p_clave_nueva, extensions.gen_salt('bf'))
    WHERE IdUsuario = p_idusuario;
END;
$$;
COMMENT ON FUNCTION fn_cambiar_clave(INTEGER, TEXT, TEXT) IS 'Cambio de contraseña (REQ-C-01 U) · Autoría: Nadibeth Buiz';

-- Registro de un visitante en una sola operación: cuenta + perfil (REQ-C-01 y REQ-C-02).
CREATE OR REPLACE FUNCTION fn_registrar_visitante(
    p_tipo_documento TEXT, p_numero_documento TEXT, p_nombres TEXT, p_apellidos TEXT,
    p_pais_origen TEXT, p_idioma_nativo TEXT, p_telefono_emergencia TEXT,
    p_grupo_sanguineo TEXT, p_clave TEXT)
RETURNS INTEGER LANGUAGE plpgsql AS $$
DECLARE v_id INTEGER;
BEGIN
    v_id := fn_crear_usuario(p_clave);
    INSERT INTO visitante (TipoDocumento, NumeroDocumento, Nombres, Apellidos, PaisOrigen,
                           IdiomaNativo, TelefonoEmergencia, GrupoSanguineo, IdUsuario)
    VALUES (p_tipo_documento, p_numero_documento, p_nombres, p_apellidos, p_pais_origen,
            p_idioma_nativo, p_telefono_emergencia, p_grupo_sanguineo, v_id);
    RETURN v_id;
END;
$$;
COMMENT ON FUNCTION fn_registrar_visitante(TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT) IS 'Registro de visitante con su cuenta (REQ-C-01, REQ-C-02) · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- 2.3 RR-C-01 · Cada usuario pertenece a exactamente un actor (categoría total)
-- El UNIQUE (IdUsuario) de cada tabla impide repetir dentro de una tabla; este
-- trigger impide que la misma cuenta esté en dos tablas o quede sin actor.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rrc01_usuario_un_actor()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
    v_id     INTEGER;
    v_actores INTEGER;
BEGIN
    v_id := CASE WHEN TG_OP = 'DELETE' THEN OLD.IdUsuario ELSE NEW.IdUsuario END;
    -- Si la cuenta ya no existe (se borró en la misma transacción), no hay nada que verificar.
    IF NOT EXISTS (SELECT 1 FROM usuario WHERE IdUsuario = v_id) THEN
        RETURN NULL;
    END IF;
    SELECT (SELECT count(*) FROM visitante   WHERE IdUsuario = v_id)
         + (SELECT count(*) FROM guia        WHERE IdUsuario = v_id)
         + (SELECT count(*) FROM comercio    WHERE IdUsuario = v_id)
         + (SELECT count(*) FROM institucion WHERE IdUsuario = v_id)
         + (SELECT count(*) FROM funcionario WHERE IdUsuario = v_id)
      INTO v_actores;
    IF v_actores <> 1 THEN
        RAISE EXCEPTION 'RR-C-01: la cuenta % debe pertenecer a exactamente un actor (tiene %).', v_id, v_actores;
    END IF;
    RETURN NULL;
END;
$$;
COMMENT ON FUNCTION fn_rrc01_usuario_un_actor() IS 'RR-C-01 (categoría USUARIO total y exclusiva) · Autoría: Nadibeth Buiz';

DROP TRIGGER IF EXISTS trg_rrc01_usuario ON usuario;
CREATE CONSTRAINT TRIGGER trg_rrc01_usuario AFTER INSERT OR UPDATE ON usuario
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rrc01_usuario_un_actor();
DROP TRIGGER IF EXISTS trg_rrc01_visitante ON visitante;
CREATE CONSTRAINT TRIGGER trg_rrc01_visitante AFTER INSERT OR UPDATE OR DELETE ON visitante
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rrc01_usuario_un_actor();
DROP TRIGGER IF EXISTS trg_rrc01_guia ON guia;
CREATE CONSTRAINT TRIGGER trg_rrc01_guia AFTER INSERT OR UPDATE OR DELETE ON guia
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rrc01_usuario_un_actor();
DROP TRIGGER IF EXISTS trg_rrc01_comercio ON comercio;
CREATE CONSTRAINT TRIGGER trg_rrc01_comercio AFTER INSERT OR UPDATE OR DELETE ON comercio
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rrc01_usuario_un_actor();
DROP TRIGGER IF EXISTS trg_rrc01_institucion ON institucion;
CREATE CONSTRAINT TRIGGER trg_rrc01_institucion AFTER INSERT OR UPDATE OR DELETE ON institucion
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rrc01_usuario_un_actor();
DROP TRIGGER IF EXISTS trg_rrc01_funcionario ON funcionario;
CREATE CONSTRAINT TRIGGER trg_rrc01_funcionario AFTER INSERT OR UPDATE OR DELETE ON funcionario
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rrc01_usuario_un_actor();

-- ---------------------------------------------------------------------------
-- 2.4 RR-C-13 (RE-30) · El oferente de un servicio es comercio, guía o institución
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rrc13_oferente_servicio()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF fn_tipo_actor(NEW.IdUsuarioOferente) NOT IN ('comercio', 'guia', 'institucion')
       OR fn_tipo_actor(NEW.IdUsuarioOferente) IS NULL THEN
        RAISE EXCEPTION 'RR-C-13: solo un comercio, un guía o una institución puede ofrecer servicios (el usuario % es %).',
            NEW.IdUsuarioOferente, coalesce(fn_tipo_actor(NEW.IdUsuarioOferente), 'desconocido');
    END IF;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION fn_rrc13_oferente_servicio() IS 'RR-C-13 (RE-30) · Autoría: Nadibeth Buiz';
DROP TRIGGER IF EXISTS trg_rrc13_servicio ON servicio;
CREATE TRIGGER trg_rrc13_servicio BEFORE INSERT OR UPDATE OF IdUsuarioOferente ON servicio
    FOR EACH ROW EXECUTE FUNCTION fn_rrc13_oferente_servicio();

-- ---------------------------------------------------------------------------
-- 2.5 RR-C-02 (RE-13) · El validador de una credencial es comercio o guía
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rrc02_validador_credencial()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF coalesce(fn_tipo_actor(NEW.IdUsuarioValidador), 'desconocido') NOT IN ('comercio', 'guia') THEN
        RAISE EXCEPTION 'RR-C-02: el validador de una credencial debe ser un comercio o un guía (el usuario % es %).',
            NEW.IdUsuarioValidador, coalesce(fn_tipo_actor(NEW.IdUsuarioValidador), 'desconocido');
    END IF;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION fn_rrc02_validador_credencial() IS 'RR-C-02 (RE-13) · Autoría: Nadibeth Buiz';
DROP TRIGGER IF EXISTS trg_rrc02_credencial ON credencial;
CREATE TRIGGER trg_rrc02_credencial BEFORE INSERT OR UPDATE OF IdUsuarioValidador ON credencial
    FOR EACH ROW EXECUTE FUNCTION fn_rrc02_validador_credencial();

-- ---------------------------------------------------------------------------
-- 2.6 RR-C-11 · Todo guía tiene al menos un idioma y al menos una especialidad
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rrc11_guia_idioma_especialidad()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
    v_rtn VARCHAR; v_lic VARCHAR;
BEGIN
    IF TG_OP = 'DELETE' THEN v_rtn := OLD.NumeroRTN; v_lic := OLD.CodigoLicencia;
    ELSE                     v_rtn := NEW.NumeroRTN; v_lic := NEW.CodigoLicencia; END IF;
    IF NOT EXISTS (SELECT 1 FROM guia WHERE NumeroRTN = v_rtn AND CodigoLicencia = v_lic) THEN
        RETURN NULL;   -- el guía se borró en la misma transacción
    END IF;
    IF NOT EXISTS (SELECT 1 FROM guia_idioma WHERE NumeroRTN = v_rtn AND CodigoLicencia = v_lic) THEN
        RAISE EXCEPTION 'RR-C-11: el guía %/% debe tener al menos un idioma.', v_rtn, v_lic;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM guia_especialidad WHERE NumeroRTN = v_rtn AND CodigoLicencia = v_lic) THEN
        RAISE EXCEPTION 'RR-C-11: el guía %/% debe tener al menos una especialidad.', v_rtn, v_lic;
    END IF;
    RETURN NULL;
END;
$$;
COMMENT ON FUNCTION fn_rrc11_guia_idioma_especialidad() IS 'RR-C-11 · Autoría: Nadibeth Buiz';
DROP TRIGGER IF EXISTS trg_rrc11_guia ON guia;
CREATE CONSTRAINT TRIGGER trg_rrc11_guia AFTER INSERT ON guia
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rrc11_guia_idioma_especialidad();
DROP TRIGGER IF EXISTS trg_rrc11_idioma ON guia_idioma;
CREATE CONSTRAINT TRIGGER trg_rrc11_idioma AFTER DELETE OR UPDATE ON guia_idioma
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rrc11_guia_idioma_especialidad();
DROP TRIGGER IF EXISTS trg_rrc11_especialidad ON guia_especialidad;
CREATE CONSTRAINT TRIGGER trg_rrc11_especialidad AFTER DELETE OR UPDATE ON guia_especialidad
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rrc11_guia_idioma_especialidad();

-- ---------------------------------------------------------------------------
-- 2.7 RR-C-04 (RE-05) · Toda experiencia incluye al menos un hito o un servicio
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rrc04_experiencia_contenido()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
    v_titulo VARCHAR; v_fecha DATE;
BEGIN
    IF TG_OP = 'DELETE' THEN v_titulo := OLD.Titulo; v_fecha := OLD.FechaActivacion;
    ELSE                     v_titulo := NEW.Titulo; v_fecha := NEW.FechaActivacion; END IF;
    IF NOT EXISTS (SELECT 1 FROM experiencia WHERE Titulo = v_titulo AND FechaActivacion = v_fecha) THEN
        RETURN NULL;   -- la experiencia se borró en la misma transacción
    END IF;
    IF NOT EXISTS (SELECT 1 FROM incluye_hito     WHERE Titulo = v_titulo AND FechaActivacion = v_fecha)
       AND NOT EXISTS (SELECT 1 FROM incluye_servicio WHERE Titulo = v_titulo AND FechaActivacion = v_fecha) THEN
        RAISE EXCEPTION 'RR-C-04: la experiencia «%» (%) debe incluir al menos un hito o un servicio.', v_titulo, v_fecha;
    END IF;
    RETURN NULL;
END;
$$;
COMMENT ON FUNCTION fn_rrc04_experiencia_contenido() IS 'RR-C-04 (RE-05) · Autoría: Nadibeth Buiz';
DROP TRIGGER IF EXISTS trg_rrc04_experiencia ON experiencia;
CREATE CONSTRAINT TRIGGER trg_rrc04_experiencia AFTER INSERT ON experiencia
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rrc04_experiencia_contenido();
DROP TRIGGER IF EXISTS trg_rrc04_incluye_hito ON incluye_hito;
CREATE CONSTRAINT TRIGGER trg_rrc04_incluye_hito AFTER DELETE OR UPDATE ON incluye_hito
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rrc04_experiencia_contenido();
DROP TRIGGER IF EXISTS trg_rrc04_incluye_servicio ON incluye_servicio;
CREATE CONSTRAINT TRIGGER trg_rrc04_incluye_servicio AFTER DELETE OR UPDATE ON incluye_servicio
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION fn_rrc04_experiencia_contenido();

-- ---------------------------------------------------------------------------
-- 2.8 RR-C-06 (RE-09) · Los hitos de una experiencia están en alguna etapa de su ruta
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rrc06_hito_en_ruta()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM experiencia x
        JOIN etapa e ON e.NombreEstado    = x.EstadoRuta
                    AND e.NombreMunicipio = x.MunicipioRuta
                    AND e.NombreRuta      = x.NombreRuta
        WHERE x.Titulo = NEW.Titulo AND x.FechaActivacion = NEW.FechaActivacion
          AND e.EstadoHito = NEW.EstadoHito AND e.MunicipioHito = NEW.MunicipioHito
          AND e.ParroquiaHito = NEW.ParroquiaHito AND e.NombreHito = NEW.NombreHito) THEN
        RAISE EXCEPTION 'RR-C-06: el hito «%» no está en ninguna etapa de la ruta de la experiencia «%».',
            NEW.NombreHito, NEW.Titulo;
    END IF;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION fn_rrc06_hito_en_ruta() IS 'RR-C-06 (RE-09) · Autoría: Nadibeth Buiz';
DROP TRIGGER IF EXISTS trg_rrc06_incluye_hito ON incluye_hito;
CREATE TRIGGER trg_rrc06_incluye_hito BEFORE INSERT OR UPDATE ON incluye_hito
    FOR EACH ROW EXECUTE FUNCTION fn_rrc06_hito_en_ruta();

-- Si la experiencia cambia de ruta, sus hitos incluidos deben seguir estando en la nueva ruta.
CREATE OR REPLACE FUNCTION fn_rrc06_cambio_ruta_experiencia()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM incluye_hito i
        WHERE i.Titulo = NEW.Titulo AND i.FechaActivacion = NEW.FechaActivacion
          AND NOT EXISTS (
              SELECT 1 FROM etapa e
              WHERE e.NombreEstado = NEW.EstadoRuta AND e.NombreMunicipio = NEW.MunicipioRuta
                AND e.NombreRuta = NEW.NombreRuta
                AND e.EstadoHito = i.EstadoHito AND e.MunicipioHito = i.MunicipioHito
                AND e.ParroquiaHito = i.ParroquiaHito AND e.NombreHito = i.NombreHito)) THEN
        RAISE EXCEPTION 'RR-C-06: la experiencia «%» incluye hitos que no están en la nueva ruta.', NEW.Titulo;
    END IF;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION fn_rrc06_cambio_ruta_experiencia() IS 'RR-C-06 al cambiar la ruta de una experiencia · Autoría: Nadibeth Buiz';
DROP TRIGGER IF EXISTS trg_rrc06_experiencia ON experiencia;
CREATE TRIGGER trg_rrc06_experiencia BEFORE UPDATE OF EstadoRuta, MunicipioRuta, NombreRuta ON experiencia
    FOR EACH ROW EXECUTE FUNCTION fn_rrc06_cambio_ruta_experiencia();

-- ---------------------------------------------------------------------------
-- 2.9 Ciclo de vida de la credencial (REQ-C-08) y RR-C-09 / RR-C-10 (RE-19 c, d)
--   · Solo se pasa de «emitido» a canjeado, cancelado o vencido; los estados
--     finales no cambian (así se canjea UNA sola vez).
--   · El canje ocurre dentro del horario del hito (si no es de libre acceso) o,
--     si el servicio lo ofrece un comercio, dentro de su horario de atención.
--   (Que el canje sea el día programado y que canjeado ⟺ FechaHoraCanje ya lo
--    garantizan los CHECK RR-C-07 y RR-C-08 de la tabla.)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_credencial_ciclo_y_horario()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
    v_libre   BOOLEAN;
    v_abre    TIME;
    v_cierra  TIME;
BEGIN
    -- Transiciones permitidas (solo en UPDATE)
    IF TG_OP = 'UPDATE' AND NEW.Estatus IS DISTINCT FROM OLD.Estatus THEN
        IF OLD.Estatus <> 'emitido' THEN
            RAISE EXCEPTION 'REQ-C-08: la credencial % ya está «%» y no puede cambiar de estatus.',
                OLD.CodigoCredencial, OLD.Estatus;
        END IF;
    END IF;
    IF TG_OP = 'UPDATE' AND OLD.Estatus <> 'emitido'
       AND (NEW.FechaHoraCanje IS DISTINCT FROM OLD.FechaHoraCanje) THEN
        RAISE EXCEPTION 'REQ-C-08: la credencial % no puede modificarse después de quedar «%».',
            OLD.CodigoCredencial, OLD.Estatus;
    END IF;

    IF NEW.FechaHoraCanje IS NOT NULL THEN
        -- RR-C-09: credencial para un hito que no es de libre acceso
        IF NEW.NombreHito IS NOT NULL THEN
            SELECT LibreAcceso INTO v_libre FROM hito
            WHERE NombreEstado = NEW.EstadoHito AND NombreMunicipio = NEW.MunicipioHito
              AND NombreParroquia = NEW.ParroquiaHito AND NombreHito = NEW.NombreHito;
            IF NOT v_libre AND NOT EXISTS (
                SELECT 1 FROM hito_horario_visita y
                WHERE y.NombreEstado = NEW.EstadoHito AND y.NombreMunicipio = NEW.MunicipioHito
                  AND y.NombreParroquia = NEW.ParroquiaHito AND y.NombreHito = NEW.NombreHito
                  AND y.DiaSemana = fn_dia_semana(NEW.FechaHoraCanje)
                  AND NEW.FechaHoraCanje::time BETWEEN y.HoraApertura AND y.HoraCierre) THEN
                RAISE EXCEPTION 'RR-C-09: el canje (%) está fuera del horario de visita de «%».',
                    NEW.FechaHoraCanje, NEW.NombreHito;
            END IF;
        END IF;
        -- RR-C-10: servicio ofrecido por un comercio
        IF NEW.CodigoServicio IS NOT NULL THEN
            SELECT c.HoraApertura, c.HoraCierre INTO v_abre, v_cierra
            FROM servicio s JOIN comercio c ON c.IdUsuario = s.IdUsuarioOferente
            WHERE s.CodigoServicio = NEW.CodigoServicio;
            IF FOUND AND NEW.FechaHoraCanje::time NOT BETWEEN v_abre AND v_cierra THEN
                RAISE EXCEPTION 'RR-C-10: el canje (%) está fuera del horario de atención del comercio (% a %).',
                    NEW.FechaHoraCanje, v_abre, v_cierra;
            END IF;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION fn_credencial_ciclo_y_horario() IS 'REQ-C-08, RR-C-09 y RR-C-10 (RE-19) · Autoría: Nadibeth Buiz';
DROP TRIGGER IF EXISTS trg_credencial_ciclo ON credencial;
CREATE TRIGGER trg_credencial_ciclo BEFORE INSERT OR UPDATE ON credencial
    FOR EACH ROW EXECUTE FUNCTION fn_credencial_ciclo_y_horario();

-- ---------------------------------------------------------------------------
-- 2.10 VA-C-01 · Canje en un paso en el punto de acceso
-- El validador escribe el código; en una sola operación se verifica todo y, si
-- procede, la credencial queda canjeada con la fecha y hora exactas. Si no,
-- devuelve el motivo (ya canjeada, cancelada, vencida, otro validador, otro día
-- o fuera de horario) sin lanzar error, para mostrarlo en pantalla (M-08).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_canjear_credencial(p_codigo TEXT, p_idusuario_validador INTEGER,
                                                 p_momento TIMESTAMP DEFAULT LOCALTIMESTAMP)
RETURNS TABLE (exito BOOLEAN, mensaje TEXT) LANGUAGE plpgsql AS $$
DECLARE c credencial%ROWTYPE;
BEGIN
    SELECT * INTO c FROM credencial WHERE CodigoCredencial = upper(p_codigo) FOR UPDATE;
    IF NOT FOUND THEN
        RETURN QUERY SELECT false, 'La credencial ' || p_codigo || ' no existe.'; RETURN;
    END IF;
    IF c.IdUsuarioValidador <> p_idusuario_validador THEN
        RETURN QUERY SELECT false, 'Esta credencial está asignada a otro validador.'; RETURN;
    END IF;
    IF c.Estatus <> 'emitido' THEN
        RETURN QUERY SELECT false, 'La credencial ya está «' || c.Estatus || '».'; RETURN;
    END IF;
    IF p_momento::date <> c.FechaHoraProgramada::date THEN
        RETURN QUERY SELECT false, 'La credencial es para el ' || to_char(c.FechaHoraProgramada, 'DD/MM/YYYY') || ', no para hoy.'; RETURN;
    END IF;
    BEGIN
        UPDATE credencial SET Estatus = 'canjeado', FechaHoraCanje = p_momento
        WHERE CodigoCredencial = c.CodigoCredencial;
    EXCEPTION WHEN raise_exception THEN
        RETURN QUERY SELECT false, 'Fuera del horario permitido: ' || SQLERRM; RETURN;
    END;
    RETURN QUERY SELECT true, 'Credencial ' || c.CodigoCredencial || ' canjeada a las ' || to_char(p_momento, 'HH24:MI') || '.';
END;
$$;
COMMENT ON FUNCTION fn_canjear_credencial(TEXT, INTEGER, TIMESTAMP) IS 'VA-C-01 · Canje en un paso · Autoría: Nadibeth Buiz';

-- ---------------------------------------------------------------------------
-- 2.11 VA-C-04 · Vencimiento automático de credenciales
-- Pasa a «vencido» toda credencial «emitida» cuya fecha programada ya pasó.
-- Se puede programar a diario con pg_cron o ejecutar a mano. Devuelve cuántas venció.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_vencer_credenciales(p_hoy DATE DEFAULT CURRENT_DATE)
RETURNS INTEGER LANGUAGE plpgsql AS $$
DECLARE v_total INTEGER;
BEGIN
    UPDATE credencial SET Estatus = 'vencido'
    WHERE Estatus = 'emitido' AND FechaHoraProgramada::date < p_hoy;
    GET DIAGNOSTICS v_total = ROW_COUNT;
    RETURN v_total;
END;
$$;
COMMENT ON FUNCTION fn_vencer_credenciales(DATE) IS 'VA-C-04 · Vencimiento automático · Autoría: Nadibeth Buiz';