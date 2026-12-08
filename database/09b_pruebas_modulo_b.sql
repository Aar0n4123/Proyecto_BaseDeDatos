-- =============================================================================
-- RutasVenezuela · Segunda entrega · Grupo 5 · UCAB · NRC 17392
-- 09b_pruebas_modulo_b.sql — Suite integral de pruebas SQL del Módulo B (Subfase 8A)
-- Autoría: Aaron Rojas
--
-- Requiere ejecutados en orden en Supabase SQL Editor:
--   00 → 01 → 02 → 03 → 04a → 04b → 04c → 05 → 05b → 06a → 06b → 06c → 07 → 08a → 08b → 08c
--
-- Cómo funciona en Supabase SQL Editor:
--   · Ejecuta todo este archivo de una sola vez (Run).
--   · Corre 64 pruebas positivas y negativas dentro de una subtransacción que se
--     revierte automáticamente al terminar (0 residuos en las 46 tablas y en la bitácora)
--     y muestra la tabla completa de resultados directamente en la pestaña «Results».
-- =============================================================================

SET TIME ZONE 'America/Caracas';

CREATE OR REPLACE FUNCTION pg_temp.fn_suite_pruebas_8a()
RETURNS TABLE (
    nro       INTEGER,
    estado    TEXT,
    bloque    TEXT,
    resultado TEXT
)
LANGUAGE plpgsql
VOLATILE
AS $$
#variable_conflict use_column
DECLARE
    v_ok             INTEGER := 0;
    v_fail           INTEGER := 0;
    v_paso           INTEGER := 0;
    v_logs           JSONB   := '[]'::jsonb;

    v_cnt            BIGINT;
    v_num            NUMERIC;
    v_bool           BOOLEAN;
    v_txt            TEXT;

    -- Actores reales tomados del seed (05b)
    v_id_visitante   INTEGER;
    v_doc_tipo_vis   VARCHAR(20);
    v_doc_num_vis    VARCHAR(30);
    v_id_guia        INTEGER;
    v_id_funcionario INTEGER;
    v_id_func_2      INTEGER;
    v_ced_func       VARCHAR(20);
    v_id_comercio    INTEGER;
    v_id_institucion INTEGER;

    -- Variables auxiliares de incidencias, prórrogas y procedimientos
    v_inc_vis        INTEGER;
    v_inc_guia       INTEGER;
    v_inc_desc       INTEGER;
    v_inc_func       INTEGER;
    v_inc_sinruta    INTEGER;
    v_inc_prelim     INTEGER;
    v_fecha_orig     TIMESTAMP;
    v_fecha_vig      TIMESTAMP;
    v_num_pror       INTEGER;
    v_notificados    INTEGER;
    v_id_notif       INTEGER;
    v_leidas         INTEGER;
    v_dur_vista      BIGINT;
    v_dur_calc       BIGINT;
    v_dist_vista     NUMERIC;
    v_dist_calc      NUMERIC;
    v_costo_vista    NUMERIC;
    v_costo_calc     NUMERIC;
BEGIN
    -- Subbloque atómico: al finalizar lanza __ROLLBACK_LIMPIO_8A__ para revertir
    -- todos los cambios en tablas/bitácora conservando v_ok, v_fail y v_logs en memoria.
    BEGIN
        -- ---------------------------------------------------------------------
        -- 0 · Preparación: actores del seed y datos base válidos (prefijo TST)
        -- ---------------------------------------------------------------------
        SELECT IdUsuario, TipoDocumento, NumeroDocumento
          INTO v_id_visitante, v_doc_tipo_vis, v_doc_num_vis
          FROM visitante ORDER BY IdUsuario LIMIT 1;
        SELECT IdUsuario INTO v_id_guia FROM guia ORDER BY IdUsuario LIMIT 1;
        SELECT IdUsuario, CedulaFuncionario INTO v_id_funcionario, v_ced_func
          FROM funcionario ORDER BY IdUsuario LIMIT 1;
        SELECT IdUsuario INTO v_id_func_2
          FROM funcionario WHERE IdUsuario <> v_id_funcionario ORDER BY IdUsuario LIMIT 1;
        SELECT IdUsuario INTO v_id_comercio FROM comercio ORDER BY IdUsuario LIMIT 1;
        SELECT IdUsuario INTO v_id_institucion FROM institucion ORDER BY IdUsuario LIMIT 1;

        IF v_id_visitante IS NULL OR v_id_guia IS NULL OR v_id_funcionario IS NULL
           OR v_id_comercio IS NULL OR v_id_institucion IS NULL THEN
            RAISE EXCEPTION 'Precondición fallida: faltan actores del seed 05b_datos_modulos_b_c.sql.';
        END IF;

        SET CONSTRAINTS ALL DEFERRED;

        INSERT INTO nodo_vial (CodigoNodo, Latitud, Longitud, Elevacion) VALUES
            ('N-TST-1', 10.500000, -66.910000, 900.00),
            ('N-TST-2', 10.501500, -66.910000, 920.00),
            ('N-TST-3', 10.503000, -66.910000, 910.00),
            ('N-TST-4', 10.504500, -66.910000, 950.00),
            ('N-TST-5', 10.510000, -66.920000, 960.00),
            ('N-TST-6', 10.511000, -66.920000, 965.00);

        INSERT INTO via (CodigoVia, Nombre, Tipo) VALUES
            ('VIA-TST-01', 'Calle Prueba 8A Principal', 'calle'),
            ('VIA-TST-02', 'Bulevar Prueba 8A Enlace',  'bulevar'),
            ('VIA-TST-03', 'Sendero Prueba 8A SinRuta', 'sendero');

        INSERT INTO tramo (CodigoVia, NumeroTramo, Longitud, EstadoOperativo, Trazado, CondicionTerreno, CodigoNodoInicio, CodigoNodoFin) VALUES
            ('VIA-TST-01', 1, 200.00, 'habilitado',   'a nivel',    'Asfaltado regular',       'N-TST-1', 'N-TST-2'),
            ('VIA-TST-01', 2, 150.00, 'habilitado',   'rampa',      'Concreto antideslizante', 'N-TST-3', 'N-TST-2'),
            ('VIA-TST-02', 1, 300.00, 'habilitado',   'a nivel',    'Adoquinado',              'N-TST-3', 'N-TST-4'),
            ('VIA-TST-02', 2, 120.00, 'cierre total', 'escalinata', 'Escalones en obra',       'N-TST-5', 'N-TST-6'),
            ('VIA-TST-03', 1, 180.00, 'habilitado',   'a nivel',    'Tierra compactada',       'N-TST-5', 'N-TST-6');

        INSERT INTO tramo_modo_permitido (CodigoVia, NumeroTramo, ModoPermitido) VALUES
            ('VIA-TST-01', 1, 'a pie'),
            ('VIA-TST-01', 1, 'vehículo adaptado'),
            ('VIA-TST-01', 2, 'a pie'),
            ('VIA-TST-01', 2, 'vehículo adaptado'),
            ('VIA-TST-02', 1, 'a pie'),
            ('VIA-TST-02', 1, 'vehículo adaptado'),
            ('VIA-TST-02', 2, 'a pie'),
            ('VIA-TST-03', 1, 'a pie');

        INSERT INTO parada (
            CodigoParada, Nombre, Modalidad, TarifaBasica, NivelAccesibilidad, EstadoOperativo,
            FrecuenciaPromedio, AforoMaximo, Latitud, Longitud, Elevacion,
            HoraApertura, HoraCierre, Techo, Iluminacion, Taquilla, Vigilancia, Estacionamiento, Bicicletero
        ) VALUES (
            'PAR-TST-01', 'Parada Prueba 8A Central', 'autobús', 1.50, 'alta', 'activa',
            10, 60, 10.501500, -66.910000, 920.00,
            '06:00', '20:00', TRUE, TRUE, TRUE, TRUE, FALSE, TRUE
        );

        INSERT INTO asociada_a (CodigoParada, CodigoVia, NumeroTramo) VALUES
            ('PAR-TST-01', 'VIA-TST-01', 1),
            ('PAR-TST-01', 'VIA-TST-01', 2);

        INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad)
        VALUES ('Distrito Capital', 'Libertador', 'Ruta Prueba 8A Fija', '08:00', 'baja');

        INSERT INTO ruta_fija (NombreEstado, NombreMunicipio, NombreRuta, ExpertoCurador)
        VALUES ('Distrito Capital', 'Libertador', 'Ruta Prueba 8A Fija', 'Curador QA 8A');

        INSERT INTO clasifica_ruta (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria)
        VALUES ('Distrito Capital', 'Libertador', 'Ruta Prueba 8A Fija', 'Plaza');

        INSERT INTO etapa (
            NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia,
            EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada
        ) VALUES
            ('Distrito Capital', 'Libertador', 'Ruta Prueba 8A Fija', 1, 0, 30,
             'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas', NULL),
            ('Distrito Capital', 'Libertador', 'Ruta Prueba 8A Fija', 2, 10, 15,
             NULL, NULL, NULL, NULL, 'PAR-TST-01');

        INSERT INTO transita (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, CodigoVia, NumeroTramo, Secuencia) VALUES
            ('Distrito Capital', 'Libertador', 'Ruta Prueba 8A Fija', 2, 'VIA-TST-01', 1, 1),
            ('Distrito Capital', 'Libertador', 'Ruta Prueba 8A Fija', 2, 'VIA-TST-01', 2, 2),
            ('Distrito Capital', 'Libertador', 'Ruta Prueba 8A Fija', 2, 'VIA-TST-02', 1, 3);

        INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad)
        VALUES ('Distrito Capital', 'Libertador', 'Ruta Prueba 8A Dinamica', '09:00', 'media');

        INSERT INTO ruta_dinamica (NombreEstado, NombreMunicipio, NombreRuta, TipoDocumento, NumeroDocumento)
        VALUES ('Distrito Capital', 'Libertador', 'Ruta Prueba 8A Dinamica', v_doc_tipo_vis, v_doc_num_vis);

        INSERT INTO ruta_dinamica_preferencia (NombreEstado, NombreMunicipio, NombreRuta, PreferenciaTransporte)
        VALUES ('Distrito Capital', 'Libertador', 'Ruta Prueba 8A Dinamica', 'a pie');

        INSERT INTO clasifica_ruta (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria)
        VALUES ('Distrito Capital', 'Libertador', 'Ruta Prueba 8A Dinamica', 'Plaza');

        INSERT INTO etapa (
            NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia,
            EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada
        ) VALUES
            ('Distrito Capital', 'Libertador', 'Ruta Prueba 8A Dinamica', 1, 0, 20,
             'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas', NULL),
            ('Distrito Capital', 'Libertador', 'Ruta Prueba 8A Dinamica', 2, 12, 25,
             'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas', NULL);

        SET CONSTRAINTS ALL IMMEDIATE;
        v_paso := v_paso + 1; v_ok := v_ok + 1;
        v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'BASE',
            'resultado', 'Inserción transaccional válida (red vial, parada, ruta fija, ruta dinámica y RR-B-08 bidireccional)');


        -- =====================================================================
        -- [1] RESTRICCIONES Y TRIGGERS RR-B-01 A RR-B-16
        -- =====================================================================

        -- RR-B-01 (negativo): etapa con hito y parada simultáneamente
        v_paso := v_paso + 1;
        BEGIN
            INSERT INTO etapa VALUES (
                'Distrito Capital', 'Libertador', 'Ruta Prueba 8A Fija', 3, 5, 10,
                'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas', 'PAR-TST-01'
            );
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-01', 'resultado', 'Permitió etapa con hito y parada a la vez');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-01', 'resultado', 'Rechaza etapa con hito y parada simultáneos');
            END IF;
        END;

        -- RR-B-01 (negativo): etapa sin hito ni parada
        v_paso := v_paso + 1;
        BEGIN
            INSERT INTO etapa VALUES (
                'Distrito Capital', 'Libertador', 'Ruta Prueba 8A Fija', 3, 5, 10,
                NULL, NULL, NULL, NULL, NULL
            );
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-01', 'resultado', 'Permitió etapa sin hito ni parada');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-01', 'resultado', 'Rechaza etapa sin hito ni parada');
            END IF;
        END;

        -- RR-B-02 (negativo): incidencia que afecta hito y tramo a la vez
        v_paso := v_paso + 1;
        BEGIN
            INSERT INTO incidencia (
                FechaEstimadaResolucion, Narrativa, Severidad,
                EstadoHito, MunicipioHito, ParroquiaHito, NombreHito,
                CodigoVia, NumeroTramo, IdUsuarioReporta
            ) VALUES (
                LOCALTIMESTAMP + INTERVAL '2 days', 'Prueba RR-B-02 doble', 'bajo',
                'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas',
                'VIA-TST-01', 1, v_id_visitante
            );
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-02', 'resultado', 'Permitió incidencia sobre hito y tramo');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-02', 'resultado', 'Rechaza incidencia sobre hito y tramo simultáneos');
            END IF;
        END;

        -- RR-B-02 (negativo): incidencia sin hito ni tramo
        v_paso := v_paso + 1;
        BEGIN
            INSERT INTO incidencia (FechaEstimadaResolucion, Narrativa, Severidad, IdUsuarioReporta)
            VALUES (LOCALTIMESTAMP + INTERVAL '2 days', 'Prueba RR-B-02 vacía', 'bajo', v_id_visitante);
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-02', 'resultado', 'Permitió incidencia sin objeto afectado');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-02', 'resultado', 'Rechaza incidencia sin hito ni tramo');
            END IF;
        END;

        -- RR-B-03 (negativo - especialización disjunta)
        v_paso := v_paso + 1;
        BEGIN
            INSERT INTO ruta_dinamica VALUES ('Distrito Capital', 'Libertador', 'Ruta Prueba 8A Fija', v_doc_tipo_vis, v_doc_num_vis);
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-03', 'resultado', 'Permitió ruta fija y dinámica a la vez');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-03', 'resultado', 'Rechaza especialización solapada fija + dinámica');
            END IF;
        END;

        -- RR-B-03 (negativo - especialización total diferida)
        v_paso := v_paso + 1;
        BEGIN
            SET CONSTRAINTS ALL DEFERRED;
            INSERT INTO ruta VALUES ('Distrito Capital', 'Libertador', 'Ruta Prueba Sin Subclase', '08:00', 'baja');
            INSERT INTO clasifica_ruta VALUES ('Distrito Capital', 'Libertador', 'Ruta Prueba Sin Subclase', 'Plaza');
            INSERT INTO etapa VALUES
                ('Distrito Capital', 'Libertador', 'Ruta Prueba Sin Subclase', 1, 0, 10, 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas', NULL),
                ('Distrito Capital', 'Libertador', 'Ruta Prueba Sin Subclase', 2, 5, 10, 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas', NULL);
            SET CONSTRAINTS ALL IMMEDIATE;
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-03', 'resultado', 'Permitió ruta sin subclase fija ni dinámica');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-03', 'resultado', 'Rechaza ruta sin especialización al confirmar (diferido)');
            END IF;
        END;

        -- RR-B-04 (negativo): ruta sin categoría
        v_paso := v_paso + 1;
        BEGIN
            SET CONSTRAINTS ALL DEFERRED;
            INSERT INTO ruta VALUES ('Distrito Capital', 'Libertador', 'Ruta Prueba Sin Cat', '08:00', 'baja');
            INSERT INTO ruta_fija VALUES ('Distrito Capital', 'Libertador', 'Ruta Prueba Sin Cat', 'Curador');
            INSERT INTO etapa VALUES
                ('Distrito Capital', 'Libertador', 'Ruta Prueba Sin Cat', 1, 0, 10, 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas', NULL),
                ('Distrito Capital', 'Libertador', 'Ruta Prueba Sin Cat', 2, 5, 10, 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas', NULL);
            SET CONSTRAINTS ALL IMMEDIATE;
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-04', 'resultado', 'Permitió ruta sin categoría');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-04', 'resultado', 'Rechaza ruta sin categoría en CLASIFICA_RUTA');
            END IF;
        END;

        -- RR-B-04 (negativo): ruta con menos de 2 etapas
        v_paso := v_paso + 1;
        BEGIN
            SET CONSTRAINTS ALL DEFERRED;
            INSERT INTO ruta VALUES ('Distrito Capital', 'Libertador', 'Ruta Prueba 1 Etapa', '08:00', 'baja');
            INSERT INTO ruta_fija VALUES ('Distrito Capital', 'Libertador', 'Ruta Prueba 1 Etapa', 'Curador');
            INSERT INTO clasifica_ruta VALUES ('Distrito Capital', 'Libertador', 'Ruta Prueba 1 Etapa', 'Plaza');
            INSERT INTO etapa VALUES
                ('Distrito Capital', 'Libertador', 'Ruta Prueba 1 Etapa', 1, 0, 10, 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas', NULL);
            SET CONSTRAINTS ALL IMMEDIATE;
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-04', 'resultado', 'Permitió ruta con 1 sola etapa');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-04', 'resultado', 'Rechaza ruta con menos de 2 etapas');
            END IF;
        END;

        -- RR-B-05 (a) (negativo): VIA sin TRAMO
        v_paso := v_paso + 1;
        BEGIN
            SET CONSTRAINTS ALL DEFERRED;
            INSERT INTO via VALUES ('VIA-TST-SOLA', 'Vía Sin Tramos', 'calle');
            SET CONSTRAINTS ALL IMMEDIATE;
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-05(a)', 'resultado', 'Permitió VIA sin tramos');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-05(a)', 'resultado', 'Rechaza VIA sin tramos (diferido)');
            END IF;
        END;

        -- RR-B-05 (b) (negativo): TRAMO sin modo permitido
        v_paso := v_paso + 1;
        BEGIN
            SET CONSTRAINTS ALL DEFERRED;
            INSERT INTO tramo VALUES ('VIA-TST-01', 99, 100.00, 'habilitado', 'a nivel', 'Asfalto', 'N-TST-1', 'N-TST-2');
            SET CONSTRAINTS ALL IMMEDIATE;
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-05(b)', 'resultado', 'Permitió TRAMO sin modo permitido');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-05(b)', 'resultado', 'Rechaza TRAMO sin modo permitido (diferido)');
            END IF;
        END;

        -- RR-B-05 (c) (negativo): PARADA sin tramo en ASOCIADA_A
        v_paso := v_paso + 1;
        BEGIN
            SET CONSTRAINTS ALL DEFERRED;
            INSERT INTO parada VALUES (
                'PAR-TST-SOLA', 'Parada Aislada', 'autobús', 0.50, 'media', 'en mantenimiento',
                15, 40, 10.501, -66.911, 900.00, '06:00', '18:00',
                FALSE, FALSE, FALSE, FALSE, FALSE, FALSE
            );
            SET CONSTRAINTS ALL IMMEDIATE;
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-05(c)', 'resultado', 'Permitió PARADA sin tramo en ASOCIADA_A');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-05(c)', 'resultado', 'Rechaza PARADA sin tramo asociado (diferido)');
            END IF;
        END;

        -- RR-B-05 (d) (negativo): RUTA_DINAMICA sin preferencia
        v_paso := v_paso + 1;
        BEGIN
            SET CONSTRAINTS ALL DEFERRED;
            INSERT INTO ruta VALUES ('Distrito Capital', 'Libertador', 'Ruta Din Sin Pref', '08:00', 'baja');
            INSERT INTO ruta_dinamica VALUES ('Distrito Capital', 'Libertador', 'Ruta Din Sin Pref', v_doc_tipo_vis, v_doc_num_vis);
            INSERT INTO clasifica_ruta VALUES ('Distrito Capital', 'Libertador', 'Ruta Din Sin Pref', 'Plaza');
            INSERT INTO etapa VALUES
                ('Distrito Capital', 'Libertador', 'Ruta Din Sin Pref', 1, 0, 10, 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas', NULL),
                ('Distrito Capital', 'Libertador', 'Ruta Din Sin Pref', 2, 5, 10, 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas', NULL);
            SET CONSTRAINTS ALL IMMEDIATE;
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-05(d)', 'resultado', 'Permitió RUTA_DINAMICA sin preferencia');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-05(d)', 'resultado', 'Rechaza RUTA_DINAMICA sin preferencia (diferido)');
            END IF;
        END;

        -- RR-B-06 (negativo): TRAMO con mismo nodo inicio y fin
        v_paso := v_paso + 1;
        BEGIN
            INSERT INTO tramo VALUES ('VIA-TST-01', 98, 50.00, 'habilitado', 'a nivel', 'Asfalto', 'N-TST-1', 'N-TST-1');
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-06', 'resultado', 'Permitió TRAMO con CodigoNodoInicio = CodigoNodoFin');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-06', 'resultado', 'Rechaza TRAMO con nodos inicio y fin iguales');
            END IF;
        END;

        -- RR-B-07 (negativo - salto de orden)
        v_paso := v_paso + 1;
        BEGIN
            INSERT INTO etapa VALUES (
                'Distrito Capital', 'Libertador', 'Ruta Prueba 8A Fija', 5, 10, 10,
                'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas', NULL
            );
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-07', 'resultado', 'Permitió salto en NumeroOrden de ETAPA');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-07', 'resultado', 'Rechaza salto de NumeroOrden en ETAPA');
            END IF;
        END;

        -- RR-B-07 (negativo - etapa 1 con TiempoTraslado <> 0)
        v_paso := v_paso + 1;
        BEGIN
            SET CONSTRAINTS ALL DEFERRED;
            INSERT INTO ruta VALUES ('Distrito Capital', 'Libertador', 'Ruta Traslado Malo', '08:00', 'baja');
            INSERT INTO etapa VALUES (
                'Distrito Capital', 'Libertador', 'Ruta Traslado Malo', 1, 15, 10,
                'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas', NULL
            );
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-07', 'resultado', 'Permitió etapa 1 con TiempoTraslado > 0');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-07', 'resultado', 'Rechaza etapa 1 con TiempoTraslado <> 0');
            END IF;
        END;

        -- RR-B-08 (negativo - salto de secuencia en TRANSITA)
        v_paso := v_paso + 1;
        BEGIN
            INSERT INTO transita VALUES ('Distrito Capital', 'Libertador', 'Ruta Prueba 8A Fija', 2, 'VIA-TST-02', 2, 5);
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-08', 'resultado', 'Permitió salto de Secuencia en TRANSITA');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-08', 'resultado', 'Rechaza salto de Secuencia en TRANSITA');
            END IF;
        END;

        -- RR-B-08 (negativo - discontinuidad de nodos)
        v_paso := v_paso + 1;
        BEGIN
            INSERT INTO transita VALUES ('Distrito Capital', 'Libertador', 'Ruta Prueba 8A Fija', 2, 'VIA-TST-02', 2, 4);
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-08', 'resultado', 'Permitió tramos consecutivos sin nodo extremo común');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-08', 'resultado', 'Rechaza discontinuidad vial en TRANSITA');
            END IF;
        END;

        -- RR-B-09 (negativo): etapa 1 hito de municipio distinto al origen de la ruta
        v_paso := v_paso + 1;
        BEGIN
            SET CONSTRAINTS ALL DEFERRED;
            INSERT INTO ruta VALUES ('Distrito Capital', 'Libertador', 'Ruta Origen Invalido', '08:00', 'baja');
            INSERT INTO etapa VALUES (
                'Distrito Capital', 'Libertador', 'Ruta Origen Invalido', 1, 0, 20,
                'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida', NULL
            );
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-09', 'resultado', 'Permitió etapa 1 con hito de otro estado/municipio');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-09', 'resultado', 'Rechaza etapa 1 hito fuera del origen de la ruta');
            END IF;
        END;

        -- RR-B-10 (negativo): comercio e institución NO pueden reportar incidencias
        v_paso := v_paso + 1;
        BEGIN
            INSERT INTO incidencia (FechaEstimadaResolucion, Narrativa, Severidad, CodigoVia, NumeroTramo, IdUsuarioReporta)
            VALUES (LOCALTIMESTAMP + INTERVAL '1 day', 'Reporte comercio inválido', 'bajo', 'VIA-TST-01', 1, v_id_comercio);
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-10', 'resultado', 'Permitió reporte de incidencia por comercio');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-10', 'resultado', 'Rechaza reporte de incidencia por comercio');
            END IF;
        END;

        v_paso := v_paso + 1;
        BEGIN
            INSERT INTO incidencia (FechaEstimadaResolucion, Narrativa, Severidad, CodigoVia, NumeroTramo, IdUsuarioReporta)
            VALUES (LOCALTIMESTAMP + INTERVAL '1 day', 'Reporte institución inválido', 'bajo', 'VIA-TST-01', 1, v_id_institucion);
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-10', 'resultado', 'Permitió reporte de incidencia por institución');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-10', 'resultado', 'Rechaza reporte de incidencia por institución');
            END IF;
        END;

        -- RR-B-11 (a) (positivo): visitante reporta crítica -> nace 'preliminar', sin gestiona, tramo sigue 'habilitado'
        v_paso := v_paso + 1;
        v_fecha_orig := date_trunc('minute', LOCALTIMESTAMP) + INTERVAL '2 days';
        INSERT INTO incidencia (
            FechaHoraDeteccion, FechaEstimadaResolucion, Narrativa, Estatus, Severidad,
            CodigoVia, NumeroTramo, IdUsuarioReporta
        ) VALUES (
            date_trunc('minute', LOCALTIMESTAMP) - INTERVAL '1 hour',
            v_fecha_orig,
            'Hundimiento severo en prueba 8A',
            'activo',
            'crítico',
            'VIA-TST-01', 1, v_id_visitante
        ) RETURNING NumeroReporte INTO v_inc_vis;

        SELECT Estatus INTO v_txt FROM incidencia WHERE NumeroReporte = v_inc_vis;
        SELECT COUNT(*) INTO v_cnt FROM gestiona WHERE NumeroReporte = v_inc_vis;
        IF v_txt = 'preliminar' AND v_cnt = 0
           AND (SELECT EstadoOperativo FROM tramo WHERE CodigoVia = 'VIA-TST-01' AND NumeroTramo = 1) = 'habilitado'
           AND EXISTS (SELECT 1 FROM notificacion WHERE IdUsuario = v_id_visitante   AND TipoNotificacion = 'obstáculo_ruta' AND Titulo LIKE 'Reporte #' || v_inc_vis || ' en verificación:%')
           AND EXISTS (SELECT 1 FROM notificacion WHERE IdUsuario = v_id_funcionario AND TipoNotificacion = 'obstáculo_ruta' AND Titulo LIKE 'Nuevo reporte #' || v_inc_vis || ' por verificar:%')
           AND EXISTS (SELECT 1 FROM notificacion WHERE IdUsuario = v_id_institucion AND TipoNotificacion = 'obstáculo_ruta' AND Titulo LIKE 'Nuevo reporte #' || v_inc_vis || ' por verificar:%') THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-11(a)/VA-B-01', 'resultado', 'Reporte de visitante nace «preliminar», sin cerrar tramo, con acuse y alertas a funcionario e institución');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-11(a)/VA-B-01', 'resultado', 'Fallo en estatus preliminar o notificaciones a visitante/funcionario/institución');
        END IF;

        -- REQ-B-08 (negativo): no se puede prorrogar una incidencia preliminar
        v_paso := v_paso + 1;
        BEGIN
            INSERT INTO prorroga VALUES (v_inc_vis, 1, v_fecha_orig + INTERVAL '1 day', 'Intento sobre preliminar');
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'REQ-B-08', 'resultado', 'Permitió prórroga sobre incidencia preliminar');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'REQ-B-08', 'resultado', 'Rechaza prórroga sobre incidencia preliminar');
            END IF;
        END;

        -- RR-B-12 (b) (negativo): FechaHoraValidacion < FechaHoraDeteccion
        v_paso := v_paso + 1;
        BEGIN
            INSERT INTO gestiona (NumeroReporte, CedulaFuncionario, FechaHoraValidacion)
            VALUES (v_inc_vis, v_ced_func, date_trunc('minute', LOCALTIMESTAMP) - INTERVAL '5 hours');
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-12(b)', 'resultado', 'Permitió FechaHoraValidacion < FechaHoraDeteccion');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-12(b)', 'resultado', 'Rechaza FechaHoraValidacion anterior a detección');
            END IF;
        END;

        -- RR-B-11(a) + Impacto crítico + RR-B-14(b) (positivo)
        v_paso := v_paso + 1;
        INSERT INTO gestiona (NumeroReporte, CedulaFuncionario, FechaHoraValidacion)
        VALUES (v_inc_vis, v_ced_func, date_trunc('minute', LOCALTIMESTAMP) - INTERVAL '30 minutes');

        SELECT Estatus INTO v_txt FROM incidencia WHERE NumeroReporte = v_inc_vis;
        SELECT DisponibleTransbordo INTO v_bool FROM v_parada_estado WHERE CodigoParada = 'PAR-TST-01';
        IF v_txt = 'activo'
           AND (SELECT EstadoOperativo FROM tramo WHERE CodigoVia = 'VIA-TST-01' AND NumeroTramo = 1) = 'cierre total'
           AND v_bool = FALSE
           AND EXISTS (SELECT 1 FROM notificacion WHERE IdUsuario = v_id_visitante   AND TipoNotificacion = 'obstáculo_ruta' AND Titulo LIKE 'Incidencia #' || v_inc_vis || ' verificada:%' AND Mensaje LIKE '%Hundimiento severo en prueba 8A%')
           AND EXISTS (SELECT 1 FROM notificacion WHERE IdUsuario = v_id_funcionario AND TipoNotificacion = 'obstáculo_ruta' AND Titulo LIKE 'Incidencia #' || v_inc_vis || ' verificada:%')
           AND EXISTS (SELECT 1 FROM notificacion WHERE IdUsuario = v_id_institucion AND TipoNotificacion = 'obstáculo_ruta' AND Titulo LIKE 'Incidencia #' || v_inc_vis || ' verificada:%') THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'VA-B-01/RR-B-14(b)', 'resultado', 'Verificar crítica cierra tramo, marca DisponibleTransbordo=FALSE y notifica a reportante, funcionarios e instituciones');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'VA-B-01/RR-B-14(b)', 'resultado', 'No aplicó cierre total, DisponibleTransbordo=FALSE o notificaciones de verificación');
        END IF;

        -- RR-B-13 / RE-18 (negativo): prórroga <= fecha estimada original
        v_paso := v_paso + 1;
        BEGIN
            INSERT INTO prorroga VALUES (v_inc_vis, 1, v_fecha_orig, 'Fecha igual a la original');
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-13/RE-18', 'resultado', 'Permitió prórroga <= fecha original');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-13/RE-18', 'resultado', 'Rechaza prórroga <= fecha estimada original');
            END IF;
        END;

        -- RR-B-13 / RE-18 (positivo): prórroga #1 conserva FechaEstimadaResolucion original
        v_paso := v_paso + 1;
        INSERT INTO prorroga VALUES (v_inc_vis, 99, v_fecha_orig + INTERVAL '2 days', 'Primera prórroga QA 8A')
        RETURNING NumeroProrroga INTO v_num_pror;

        SELECT FechaResolucionVigente INTO v_fecha_vig FROM v_incidencia_detalle WHERE NumeroReporte = v_inc_vis;
        IF v_num_pror = 1
           AND (SELECT FechaEstimadaResolucion FROM incidencia WHERE NumeroReporte = v_inc_vis) = v_fecha_orig
           AND v_fecha_vig = v_fecha_orig + INTERVAL '2 days' THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-13/RE-18', 'resultado', 'Prórroga #1 correlativa conserva fecha original y actualiza FechaResolucionVigente');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-13/RE-18', 'resultado', 'Fallo en numeración o preservación de FechaEstimadaResolucion');
        END IF;

        -- 08b sp_registrar_prorroga_incidencia (positivo): prórroga #2 + alerta al reportante
        v_paso := v_paso + 1;
        CALL sp_registrar_prorroga_incidencia(
            v_inc_vis,
            v_fecha_orig + INTERVAL '5 days',
            'Segunda prórroga vía sp_registrar_prorroga_incidencia',
            v_num_pror
        );
        IF v_num_pror = 2
           AND EXISTS (
               SELECT 1 FROM notificacion
                WHERE IdUsuario = v_id_visitante
                  AND Titulo LIKE 'Prórroga #2 en incidencia #' || v_inc_vis || '%'
           ) THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', '08b SP_PRORROGA', 'resultado', 'sp_registrar_prorroga_incidencia registró prórroga #2 y notificó al reportante');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', '08b SP_PRORROGA', 'resultado', 'No registró prórroga #2 o notificación');
        END IF;

        -- 08b sp_registrar_prorroga_incidencia (negativo): justificación vacía
        v_paso := v_paso + 1;
        BEGIN
            CALL sp_registrar_prorroga_incidencia(v_inc_vis, v_fecha_orig + INTERVAL '8 days', '   ', v_num_pror);
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', '08b SP_PRORROGA', 'resultado', 'Aceptó justificación vacía');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', '08b SP_PRORROGA', 'resultado', 'Rechaza justificación vacía');
            END IF;
        END;

        -- RE-18 (negativo): fecha posterior a original pero <= última prórroga (#2)
        v_paso := v_paso + 1;
        BEGIN
            INSERT INTO prorroga VALUES (v_inc_vis, 1, v_fecha_orig + INTERVAL '4 days', 'No supera prórroga #2');
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RE-18', 'resultado', 'Permitió prórroga <= última prórroga');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RE-18', 'resultado', 'Rechaza prórroga <= última prórroga vigente');
            END IF;
        END;

        -- REQ-B-08 (negativo): inmutabilidad de PRORROGA (UPDATE y DELETE directos prohibidos)
        v_paso := v_paso + 1;
        BEGIN
            UPDATE prorroga SET Justificacion = 'Alterada' WHERE NumeroReporte = v_inc_vis AND NumeroProrroga = 1;
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'REQ-B-08', 'resultado', 'Permitió UPDATE en PRORROGA');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'REQ-B-08', 'resultado', 'Impide UPDATE directo en PRORROGA');
            END IF;
        END;

        v_paso := v_paso + 1;
        BEGIN
            DELETE FROM prorroga WHERE NumeroReporte = v_inc_vis AND NumeroProrroga = 1;
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'REQ-B-08', 'resultado', 'Permitió DELETE directo en PRORROGA');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'REQ-B-08', 'resultado', 'Impide DELETE directo en PRORROGA');
            END IF;
        END;

        -- RR-B-12 (b) (negativo): FechaHoraCierre < FechaHoraValidacion
        v_paso := v_paso + 1;
        BEGIN
            UPDATE gestiona
               SET FechaHoraCierre = FechaHoraValidacion - INTERVAL '5 minutes'
             WHERE NumeroReporte = v_inc_vis;
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-12(b)', 'resultado', 'Permitió FechaHoraCierre < FechaHoraValidacion');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-12(b)', 'resultado', 'Rechaza FechaHoraCierre anterior a validación');
            END IF;
        END;

        -- RR-B-12 (a) (positivo): cerrar GESTIONA pasa a 'resuelto', rehabilita tramo y restaura DisponibleTransbordo=TRUE
        v_paso := v_paso + 1;
        UPDATE gestiona
           SET FechaHoraCierre = date_trunc('minute', LOCALTIMESTAMP)
         WHERE NumeroReporte = v_inc_vis;

        SELECT Estatus INTO v_txt FROM incidencia WHERE NumeroReporte = v_inc_vis;
        SELECT DisponibleTransbordo INTO v_bool FROM v_parada_estado WHERE CodigoParada = 'PAR-TST-01';
        IF v_txt = 'resuelto'
           AND (SELECT EstadoOperativo FROM tramo WHERE CodigoVia = 'VIA-TST-01' AND NumeroTramo = 1) = 'habilitado'
           AND v_bool = TRUE THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-12(a)', 'resultado', 'Cierre pasa a «resuelto», rehabilita tramo y restaura DisponibleTransbordo=TRUE');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-12(a)', 'resultado', 'Fallo al resolver incidencia o rehabilitar tramo');
        END IF;

        -- REQ-B-08 (negativo): no se puede prorrogar una incidencia ya resuelta
        v_paso := v_paso + 1;
        BEGIN
            INSERT INTO prorroga VALUES (v_inc_vis, 1, v_fecha_orig + INTERVAL '10 days', 'Intento sobre resuelta');
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'REQ-B-08', 'resultado', 'Permitió prórroga sobre incidencia resuelta');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'REQ-B-08', 'resultado', 'Rechaza prórroga sobre incidencia resuelta');
            END IF;
        END;

        -- RR-B-11 (b) (positivo): funcionario reporta en hito -> nace 'activo', con GESTIONA propia y alerta 'hito_cerrado'
        v_paso := v_paso + 1;
        INSERT INTO incidencia (
            FechaEstimadaResolucion, Narrativa, Estatus, Severidad,
            EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, IdUsuarioReporta
        ) VALUES (
            LOCALTIMESTAMP + INTERVAL '3 days',
            'Mantenimiento preventivo de prueba 8A en hito',
            'preliminar',
            'medio',
            'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas',
            v_id_funcionario
        ) RETURNING NumeroReporte INTO v_inc_func;

        IF (SELECT Estatus FROM incidencia WHERE NumeroReporte = v_inc_func) = 'activo'
           AND EXISTS (SELECT 1 FROM gestiona WHERE NumeroReporte = v_inc_func AND CedulaFuncionario = v_ced_func)
           AND EXISTS (SELECT 1 FROM notificacion WHERE IdUsuario = v_id_funcionario AND TipoNotificacion = 'hito_cerrado' AND Titulo LIKE 'Incidencia #' || v_inc_func || ' registrada y verificada:%' AND Mensaje LIKE '%Mantenimiento preventivo de prueba 8A en hito%')
           AND EXISTS (SELECT 1 FROM notificacion WHERE IdUsuario = v_id_institucion AND TipoNotificacion = 'hito_cerrado' AND Titulo LIKE 'Nueva incidencia #' || v_inc_func || ' verificada:%')
           AND (v_id_func_2 IS NULL OR EXISTS (SELECT 1 FROM notificacion WHERE IdUsuario = v_id_func_2 AND TipoNotificacion = 'hito_cerrado' AND Titulo LIKE 'Nueva incidencia #' || v_inc_func || ' verificada:%')) THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-11(b)/VA-B-01', 'resultado', 'Reporte de funcionario nace «activo», auto-gestionado y notifica a funcionarios e instituciones');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-11(b)/VA-B-01', 'resultado', 'Fallo en activación automática o notificaciones a funcionarios/institución');
        END IF;

        -- VA-B-01 (positivo): guía reporta incidencia -> nace 'preliminar', recibe acuse de verificación y alerta a funcionario e institución
        v_paso := v_paso + 1;
        INSERT INTO incidencia (
            FechaHoraDeteccion, FechaEstimadaResolucion, Narrativa, Severidad,
            EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, IdUsuarioReporta
        ) VALUES (
            date_trunc('minute', LOCALTIMESTAMP) - INTERVAL '20 minutes',
            LOCALTIMESTAMP + INTERVAL '2 days',
            'Baranda floja reportada por guía en prueba 8A',
            'medio',
            'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas',
            v_id_guia
        ) RETURNING NumeroReporte INTO v_inc_guia;

        IF (SELECT Estatus FROM incidencia WHERE NumeroReporte = v_inc_guia) = 'preliminar'
           AND EXISTS (SELECT 1 FROM notificacion WHERE IdUsuario = v_id_guia        AND TipoNotificacion = 'hito_cerrado' AND Titulo LIKE 'Reporte #' || v_inc_guia || ' en verificación:%' AND Mensaje LIKE '%está siendo verificado%')
           AND EXISTS (SELECT 1 FROM notificacion WHERE IdUsuario = v_id_funcionario AND TipoNotificacion = 'hito_cerrado' AND Titulo LIKE 'Nuevo reporte #' || v_inc_guia || ' por verificar:%')
           AND EXISTS (SELECT 1 FROM notificacion WHERE IdUsuario = v_id_institucion AND TipoNotificacion = 'hito_cerrado' AND Titulo LIKE 'Nuevo reporte #' || v_inc_guia || ' por verificar:%') THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'VA-B-01 GUÍA', 'resultado', 'Reporte de guía nace «preliminar», notifica al guía que está siendo verificado y alerta a funcionarios e instituciones');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'VA-B-01 GUÍA', 'resultado', 'Fallo en acuse al guía o alertas a funcionarios e instituciones');
        END IF;

        -- VA-B-01 (positivo): verificación del reporte del guía notifica al guía, funcionarios e instituciones
        v_paso := v_paso + 1;
        INSERT INTO gestiona (NumeroReporte, CedulaFuncionario, FechaHoraValidacion)
        VALUES (v_inc_guia, v_ced_func, date_trunc('minute', LOCALTIMESTAMP) - INTERVAL '5 minutes');

        IF (SELECT Estatus FROM incidencia WHERE NumeroReporte = v_inc_guia) = 'activo'
           AND EXISTS (SELECT 1 FROM notificacion WHERE IdUsuario = v_id_guia        AND TipoNotificacion = 'hito_cerrado' AND Titulo LIKE 'Incidencia #' || v_inc_guia || ' verificada:%')
           AND EXISTS (SELECT 1 FROM notificacion WHERE IdUsuario = v_id_funcionario AND TipoNotificacion = 'hito_cerrado' AND Titulo LIKE 'Incidencia #' || v_inc_guia || ' verificada:%')
           AND EXISTS (SELECT 1 FROM notificacion WHERE IdUsuario = v_id_institucion AND TipoNotificacion = 'hito_cerrado' AND Titulo LIKE 'Incidencia #' || v_inc_guia || ' verificada:%') THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'VA-B-01 VERIF', 'resultado', 'Verificar reporte de guía activa la incidencia y notifica al guía, funcionarios e instituciones');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'VA-B-01 VERIF', 'resultado', 'Fallo al notificar verificación al guía, funcionarios o instituciones');
        END IF;

        -- REQ-B-07 (positivo): descarte directo (GESTIONA con FechaHoraCierre) pasa a 'resuelto' sin activar ni emitir alerta de verificación
        v_paso := v_paso + 1;
        INSERT INTO incidencia (
            FechaHoraDeteccion, FechaEstimadaResolucion, Narrativa, Severidad,
            CodigoVia, NumeroTramo, IdUsuarioReporta
        ) VALUES (
            date_trunc('minute', LOCALTIMESTAMP) - INTERVAL '10 minutes',
            LOCALTIMESTAMP + INTERVAL '1 day',
            'Reporte duplicado para descarte directo 8A',
            'crítico',
            'VIA-TST-01', 2, v_id_guia
        ) RETURNING NumeroReporte INTO v_inc_desc;

        INSERT INTO gestiona (NumeroReporte, CedulaFuncionario, FechaHoraValidacion, FechaHoraCierre)
        VALUES (v_inc_desc, v_ced_func, date_trunc('minute', LOCALTIMESTAMP), date_trunc('minute', LOCALTIMESTAMP));

        IF (SELECT Estatus FROM incidencia WHERE NumeroReporte = v_inc_desc) = 'resuelto'
           AND (SELECT EstadoOperativo FROM tramo WHERE CodigoVia = 'VIA-TST-01' AND NumeroTramo = 2) = 'habilitado'
           AND NOT EXISTS (SELECT 1 FROM notificacion WHERE Titulo LIKE 'Incidencia #' || v_inc_desc || ' verificada:%') THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'REQ-B-07 DESCARTE', 'resultado', 'Descarte directo pasa preliminar->resuelto sin cerrar tramo ni emitir falsa alerta de verificación');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'REQ-B-07 DESCARTE', 'resultado', 'El descarte directo activó el tramo o emitió falsa notificación de verificación');
        END IF;

        -- RR-B-14 (a) (negativo): parada activa cuyo único tramo está en 'cierre total'
        v_paso := v_paso + 1;
        BEGIN
            SET CONSTRAINTS ALL DEFERRED;
            INSERT INTO parada VALUES (
                'PAR-TST-CER', 'Parada Sin Salida', 'autobús', 0.50, 'baja', 'activa',
                15, 40, 10.510, -66.920, 960.00, '06:00', '18:00',
                FALSE, FALSE, FALSE, FALSE, FALSE, FALSE
            );
            INSERT INTO asociada_a VALUES ('PAR-TST-CER', 'VIA-TST-02', 2);
            SET CONSTRAINTS ALL IMMEDIATE;
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-14(a)', 'resultado', 'Permitió parada activa solo asociada a tramo en cierre total');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-14(a)', 'resultado', 'Rechaza parada activa sin ningún tramo transitable');
            END IF;
        END;

        -- RR-B-15 (negativo): parada con HoraApertura >= HoraCierre
        v_paso := v_paso + 1;
        BEGIN
            INSERT INTO parada VALUES (
                'PAR-TST-HOR', 'Parada Horario Malo', 'metro', 0.50, 'alta', 'en mantenimiento',
                5, 200, 10.501, -66.911, 900.00, '20:00', '06:00',
                TRUE, TRUE, TRUE, TRUE, FALSE, FALSE
            );
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-15', 'resultado', 'Permitió HoraApertura >= HoraCierre');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-15', 'resultado', 'Rechaza parada con HoraApertura >= HoraCierre');
            END IF;
        END;

        -- RR-B-16 (negativo): dominios CHECK con tildes exactas y fechas coherentes
        v_paso := v_paso + 1;
        BEGIN
            INSERT INTO incidencia (FechaEstimadaResolucion, Narrativa, Severidad, CodigoVia, NumeroTramo, IdUsuarioReporta)
            VALUES (LOCALTIMESTAMP + INTERVAL '1 day', 'Sin tilde', 'critico', 'VIA-TST-01', 1, v_id_visitante);
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-16', 'resultado', 'Aceptó severidad sin tilde (critico)');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-16', 'resultado', 'Exige tildes exactas en dominios CHECK');
            END IF;
        END;

        v_paso := v_paso + 1;
        BEGIN
            INSERT INTO incidencia (
                FechaHoraDeteccion, FechaEstimadaResolucion, Narrativa, Severidad, CodigoVia, NumeroTramo, IdUsuarioReporta
            ) VALUES (
                LOCALTIMESTAMP, LOCALTIMESTAMP - INTERVAL '1 hour', 'Fecha invertida', 'bajo', 'VIA-TST-01', 1, v_id_visitante
            );
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RR-B-16', 'resultado', 'Permitió FechaEstimadaResolucion < FechaHoraDeteccion');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RR-B-16', 'resultado', 'Rechaza FechaEstimadaResolucion anterior a detección');
            END IF;
        END;


        -- =====================================================================
        -- [2] UTILIDAD HAVERSINE Y VISTAS DERIVADAS (06a)
        -- =====================================================================

        v_paso := v_paso + 1;
        IF fn_distancia_haversine_m(10.5062, -66.91435, 10.5062, -66.91435) = 0
           AND fn_distancia_haversine_m(10.5062, -66.91435, 10.6428, -71.61615) > 500000 THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', '06a Haversine', 'resultado', 'Distancia nula (0 m) y distancia Caracas-Maracaibo (> 500 km) coherentes');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', '06a Haversine', 'resultado', 'fn_distancia_haversine_m devolvió valor inesperado');
        END IF;

        v_paso := v_paso + 1;
        SELECT Desnivel INTO v_num FROM v_tramo_con_desnivel WHERE CodigoVia = 'VIA-TST-01' AND NumeroTramo = 1;
        IF v_num = 20.00
           AND (SELECT PendientePorcentaje FROM v_tramo_con_desnivel WHERE CodigoVia = 'VIA-TST-01' AND NumeroTramo = 1) = 10.00 THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', '06a RE-27', 'resultado', 'v_tramo_con_desnivel calcula Desnivel (+20 m) y PendientePorcentaje (10%) exactos');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', '06a RE-27', 'resultado', 'Desnivel o pendiente incorrectos en v_tramo_con_desnivel');
        END IF;

        v_paso := v_paso + 1;
        SELECT DuracionEstimada, DistanciaTotalMetros, CostoBaseParadas
          INTO v_dur_vista, v_dist_vista, v_costo_vista
          FROM v_ruta_resumen
         WHERE NombreEstado = 'Distrito Capital' AND NombreMunicipio = 'Libertador' AND NombreRuta = 'Ruta Prueba 8A Fija';

        SELECT TiempoAcumuladoMin, DistanciaAcumuladaMetros, CostoAcumulado
          INTO v_dur_calc, v_dist_calc, v_costo_calc
          FROM fn_vab02_calculadora_ruta('Distrito Capital', 'Libertador', 'Ruta Prueba 8A Fija')
         ORDER BY NumeroOrden DESC LIMIT 1;

        IF v_dur_vista = 55 AND v_dist_vista = 650.00 AND v_costo_vista = 1.50
           AND v_dur_vista = v_dur_calc AND v_dist_vista = v_dist_calc AND v_costo_vista = v_costo_calc THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'RE-26 / VA-B-02', 'resultado', 'v_ruta_resumen y calculadora coinciden (55 min, 650 m, costo 1.50)');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'RE-26 / VA-B-02', 'resultado', 'Discrepancia entre v_ruta_resumen y fn_vab02_calculadora_ruta');
        END IF;


        -- =====================================================================
        -- [3] CONSULTAS COMPLEJAS CON-02, CON-03 Y CON-06 (06a)
        -- =====================================================================

        v_paso := v_paso + 1;
        SELECT COUNT(*) INTO v_cnt
          FROM fn_con02_rutas_por_categoria_territorio('Patrimonio religioso', 'Distrito Capital', 'Libertador');
        IF v_cnt >= 1 THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'CON-02', 'resultado', v_cnt || ' ruta(s) encontradas en Patrimonio religioso / Distrito Capital');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'CON-02', 'resultado', 'No devolvió rutas esperadas');
        END IF;

        v_paso := v_paso + 1;
        SELECT COUNT(*) INTO v_cnt
          FROM fn_con03_servicios_en_ruta(
              'Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico', 'alimentación', 500, 1
          );
        IF v_cnt >= 1 THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'CON-03', 'resultado', v_cnt || ' servicio(s) de alimentación a <= 500 m en Ruta del Libertador');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'CON-03', 'resultado', 'No devolvió servicios cercanos');
        END IF;

        v_paso := v_paso + 1;
        SELECT COUNT(*) INTO v_cnt
          FROM fn_con06_paradas_y_estado_vial_ruta(
              'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José', TRUE
          );
        IF v_cnt >= 1 THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'CON-06', 'resultado', v_cnt || ' fila(s) de parada/tramo en Caracas en Metro');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'CON-06', 'resultado', 'No devolvió paradas/tramos');
        END IF;


        -- =====================================================================
        -- [4] VALOR AGREGADO VA-B-01 Y VA-B-03 (06a)
        -- =====================================================================

        v_paso := v_paso + 1;
        SELECT IdNotificacion INTO v_id_notif
          FROM fn_vab01_notificaciones_usuario(v_id_visitante, TRUE)
         LIMIT 1;
        v_bool := fn_vab01_marcar_notificacion_leida(v_id_notif, v_id_visitante);
        v_leidas := fn_vab01_marcar_todas_leidas(v_id_visitante);
        SELECT COUNT(*) INTO v_cnt FROM fn_vab01_notificaciones_usuario(v_id_visitante, TRUE);

        IF v_id_notif IS NOT NULL AND v_bool = TRUE AND v_cnt = 0 THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'VA-B-01', 'resultado', 'Bandeja, lectura individual (#' || v_id_notif || ') y lectura masiva (' || v_leidas || ' adicionales) OK');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'VA-B-01', 'resultado', 'Fallo en bandeja o marcado de notificaciones');
        END IF;

        v_paso := v_paso + 1;
        SELECT COUNT(*) INTO v_cnt
          FROM fn_vab03_buscar_rutas_accesibles(
              p_estado              => 'Distrito Capital',
              p_dificultad          => 'baja',
              p_modo_permitido      => 'vehículo adaptado',
              p_solo_trazado_acces  => TRUE,
              p_sin_cierres_totales => TRUE,
              p_techo               => TRUE,
              p_iluminacion         => TRUE,
              p_vigilancia          => TRUE,
              p_bicicletero         => TRUE,
              p_nivel_accesib       => 'alta'
          )
         WHERE NombreRuta = 'Ruta Prueba 8A Fija';

        IF v_cnt = 1 THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'VA-B-03', 'resultado', 'Búsqueda avanzada encontró la ruta compatible con todos los criterios de accesibilidad');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'VA-B-03', 'resultado', 'No devolvió la ruta accesible esperada');
        END IF;


        -- =====================================================================
        -- [5] REPORTES ESTRATÉGICOS REP-B-01 A REP-B-04 (06b)
        -- =====================================================================

        v_paso := v_paso + 1;
        INSERT INTO incidencia (
            FechaEstimadaResolucion, Narrativa, Severidad, CodigoVia, NumeroTramo, IdUsuarioReporta
        ) VALUES (
            LOCALTIMESTAMP + INTERVAL '2 days', 'Incidencia en tramo sin ruta 8A', 'bajo',
            'VIA-TST-03', 1, v_id_funcionario
        ) RETURNING NumeroReporte INTO v_inc_sinruta;

        IF EXISTS (SELECT 1 FROM v_rep_b01_incidencias_region r WHERE r.Estado = 'Sin región' AND r.Municipio = 'Sin región')
           AND (SELECT COUNT(*) FROM v_rep_b01_incidencias_region) >= 2 THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'REP-B-01', 'resultado', 'Agrupa incidencias por región e incluye «Sin región» para tramo sin rutas');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'REP-B-01', 'resultado', 'No devolvió «Sin región» para tramo sin rutas');
        END IF;

        v_paso := v_paso + 1;
        SELECT COUNT(*) INTO v_cnt
          FROM v_rep_b02_transitabilidad_tramos
         WHERE IncidenciasHistoricas > 0 AND DuracionAcumuladaCierresHoras >= 0;
        IF v_cnt >= 1 THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'REP-B-02', 'resultado', v_cnt || ' tramo(s) con historial y duración acumulada de cierres >= 0 h');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'REP-B-02', 'resultado', 'Sin tramos con incidencias en v_rep_b02_transitabilidad_tramos');
        END IF;

        v_paso := v_paso + 1;
        SELECT COUNT(*) INTO v_cnt FROM v_rep_b03_estado_paradas;
        IF v_cnt >= 1 THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'REP-B-03', 'resultado', v_cnt || ' parada(s) con novedad operacional o vial adyacente');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'REP-B-03', 'resultado', 'v_rep_b03_estado_paradas no devolvió filas');
        END IF;

        v_paso := v_paso + 1;
        SELECT COUNT(*) INTO v_cnt FROM v_rep_b04_demanda_rutas WHERE RecorridosCompletados > 0;
        IF v_cnt >= 1 THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'REP-B-04', 'resultado', v_cnt || ' fila(s) ruta-categoría con recorridos completados y valoraciones');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'REP-B-04', 'resultado', 'Sin rutas con recorridos completados en v_rep_b04_demanda_rutas');
        END IF;


        -- =====================================================================
        -- [6] DISEÑO FÍSICO Y PROCEDIMIENTOS DE 08b
        -- =====================================================================

        v_paso := v_paso + 1;
        SELECT COUNT(*) INTO v_cnt
          FROM pg_indexes
         WHERE schemaname = 'public'
           AND indexname IN (
               'idx_tramo_nodo_inicio', 'idx_tramo_nodo_fin', 'idx_ruta_dinamica_visitante',
               'idx_clasifica_ruta_categoria', 'idx_etapa_hito', 'idx_etapa_parada',
               'idx_transita_tramo', 'idx_asociada_a_tramo', 'idx_cercana_a_hito',
               'idx_incidencia_tramo_activa', 'idx_incidencia_hito_activa',
               'idx_notificacion_usuario_lectura'
           );
        IF v_cnt = 12 THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', '08b ÍNDICES', 'resultado', 'Los 12 índices secundarios del Módulo B existen');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', '08b ÍNDICES', 'resultado', 'Esperados 12 índices, encontrados ' || v_cnt || ' (¿falta ejecutar 08b?)');
        END IF;

        v_paso := v_paso + 1;
        CALL sp_notificar_afectados_incidencia(1, v_notificados);
        IF v_notificados >= 2 THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', '08b SP_NOTIFICAR', 'resultado', 'sp_notificar_afectados_incidencia notificó con cursor explícito a ' || v_notificados || ' visitante(s) en incidencia #1');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', '08b SP_NOTIFICAR', 'resultado', 'Esperados >= 2 notificados en incidencia #1, obtuvo ' || COALESCE(v_notificados, -1));
        END IF;

        v_paso := v_paso + 1;
        INSERT INTO incidencia (
            FechaEstimadaResolucion, Narrativa, Severidad, CodigoVia, NumeroTramo, IdUsuarioReporta
        ) VALUES (
            LOCALTIMESTAMP + INTERVAL '2 days', 'Incidencia preliminar de prueba 8A para sp_notificar', 'bajo',
            'VIA-TST-03', 1, v_id_visitante
        ) RETURNING NumeroReporte INTO v_inc_prelim;

        BEGIN
            CALL sp_notificar_afectados_incidencia(v_inc_prelim, v_notificados);
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', '08b SP_NOTIFICAR', 'resultado', 'Aceptó incidencia preliminar (#' || v_inc_prelim || ')');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', '08b SP_NOTIFICAR', 'resultado', 'Rechaza incidencia no activa (#' || v_inc_prelim || ' preliminar)');
            END IF;
        END;

        v_paso := v_paso + 1;
        IF has_function_privilege('rol_funcionario', 'sp_notificar_afectados_incidencia(integer, integer)', 'EXECUTE')
           AND has_function_privilege('rol_admin',       'sp_notificar_afectados_incidencia(integer, integer)', 'EXECUTE')
           AND NOT has_function_privilege('rol_visitante','sp_notificar_afectados_incidencia(integer, integer)', 'EXECUTE')
           AND has_function_privilege('rol_funcionario', 'sp_registrar_prorroga_incidencia(integer, timestamp without time zone, text, integer)', 'EXECUTE')
           AND NOT has_function_privilege('rol_visitante','sp_registrar_prorroga_incidencia(integer, timestamp without time zone, text, integer)', 'EXECUTE') THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', '08b DCL', 'resultado', 'EXECUTE concedido a rol_funcionario/rol_admin y denegado a rol_visitante');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', '08b DCL', 'resultado', 'Privilegios EXECUTE sobre procedimientos 08b no coinciden (re-ejecutar 08b tras 07)');
        END IF;


        -- =====================================================================
        -- [7] SEGURIDAD INTEGRAL Y AUDITORÍA (07_seguridad.sql)
        -- =====================================================================

        v_paso := v_paso + 1;
        SELECT COUNT(*) INTO v_cnt
          FROM pg_roles
         WHERE rolname IN (
             'app_rutas', 'rol_admin', 'rol_visitante', 'rol_guia',
             'rol_comercio', 'rol_institucion', 'rol_funcionario', 'rol_auditor'
         );
        IF v_cnt = 8 THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', '07 ROLES', 'resultado', 'Existen app_rutas (NOINHERIT) y los 7 roles NOLOGIN');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', '07 ROLES', 'resultado', 'Esperados 8 roles, encontrados ' || v_cnt);
        END IF;

        v_paso := v_paso + 1;
        SELECT COUNT(DISTINCT event_object_table) INTO v_cnt
          FROM information_schema.triggers
         WHERE trigger_schema = 'public' AND trigger_name = 'trg_auditoria';
        IF v_cnt = 46 THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', '07 AUDITORÍA', 'resultado', 'trg_auditoria instalado en las 46 tablas del modelo');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', '07 AUDITORÍA', 'resultado', 'Esperadas 46 tablas con trg_auditoria, encontradas ' || v_cnt);
        END IF;

        v_paso := v_paso + 1;
        SELECT Exito INTO v_bool FROM fn_login_sistema('admin', 'AdminRutas2026', 'admin', NULL, '127.0.0.1');
        IF v_bool = TRUE
           AND (SELECT Exito FROM fn_login_sistema('admin', 'ClaveIncorrecta', 'admin', NULL, '127.0.0.1')) = FALSE THEN
            v_ok := v_ok + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', '07 LOGIN', 'resultado', 'fn_login_sistema autentica admin válido y rechaza contraseña incorrecta');
        ELSE
            v_fail := v_fail + 1;
            v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', '07 LOGIN', 'resultado', 'fn_login_sistema no devolvió el resultado esperado');
        END IF;

        v_paso := v_paso + 1;
        BEGIN
            DELETE FROM bitacora_auditoria WHERE IdBitacora = (SELECT MAX(IdBitacora) FROM bitacora_auditoria);
            RAISE EXCEPTION '__NO_BLOQUEO__';
        EXCEPTION WHEN OTHERS THEN
            IF SQLERRM = '__NO_BLOQUEO__' THEN
                v_fail := v_fail + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', '07 BITÁCORA', 'resultado', 'Permitió DELETE sobre bitacora_auditoria');
            ELSE
                v_ok := v_ok + 1;
                v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', '07 BITÁCORA', 'resultado', 'Impide eliminar registros de bitacora_auditoria (inmutable)');
            END IF;
        END;

        -- Verificar que no quedó ninguna restricción diferida rota antes de revertir
        SET CONSTRAINTS ALL IMMEDIATE;

        -- Forzar rollback limpio de toda la subtransacción de pruebas
        RAISE EXCEPTION '__ROLLBACK_LIMPIO_8A__';

    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM <> '__ROLLBACK_LIMPIO_8A__' THEN
            RAISE;
        END IF;
    END;

    -- Comprobar fuera de la subtransacción que la BD quedó intacta (0 residuos)
    v_paso := v_paso + 1;
    IF NOT EXISTS (SELECT 1 FROM via WHERE CodigoVia LIKE 'VIA-TST-%')
       AND NOT EXISTS (SELECT 1 FROM nodo_vial WHERE CodigoNodo LIKE 'N-TST-%')
       AND NOT EXISTS (SELECT 1 FROM bitacora_auditoria WHERE ClaveRegistro LIKE '%TST%') THEN
        v_ok := v_ok + 1;
        v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'OK', 'bloque', 'ROLLBACK', 'resultado', 'Transacción de prueba revertida al 100%: 0 residuos en tablas y bitácora');
    ELSE
        v_fail := v_fail + 1;
        v_logs := v_logs || jsonb_build_object('nro', v_paso, 'estado', 'FAIL', 'bloque', 'ROLLBACK', 'resultado', 'Quedaron datos residuales de prueba');
    END IF;

    -- Fila 0: Resumen general al inicio de la tabla en Results
    RETURN QUERY
    SELECT 0 AS nro,
           CASE WHEN v_fail = 0 THEN 'APROBADO' ELSE 'CON FALLOS' END AS estado,
           'RESUMEN 8A'::TEXT AS bloque,
           format('TOTAL: %s | APROBADAS: %s | FALLIDAS: %s', v_ok + v_fail, v_ok, v_fail) AS resultado
    UNION ALL
    SELECT (elem->>'nro')::INTEGER,
           elem->>'estado',
           elem->>'bloque',
           elem->>'resultado'
      FROM jsonb_array_elements(v_logs) AS elem
     ORDER BY 1;
END;
$$;

SELECT * FROM pg_temp.fn_suite_pruebas_8a();
