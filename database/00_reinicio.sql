-- ============================================================================
-- RutasVenezuela · Segunda entrega · Grupo 5 · NRC 17392
-- 00_reinicio.sql — Reinicio del esquema y configuración del ambiente
-- Autoría: Aaron Rojas (ambiente de desarrollo, actividad 15 del cronograma)
-- Gestor: PostgreSQL (Supabase) · Lenguaje procedimental: PL/pgSQL (P-01)
--
-- Orden de ejecución completo (SQL Editor de Supabase, un archivo a la vez):
--   00_reinicio → 01_modulo_a → 02_modulo_b → 03_modulo_c
--   → 04a/04b/04c (FK entre módulos + triggers) → 05_datos → 06_vistas → 07_seguridad
--
-- ¡CUIDADO! Este script BORRA las 46 tablas del proyecto y todos sus datos.
-- ============================================================================

-- 1. DROP: se borran las 46 relaciones del modelo (sección 8.3).
--    CASCADE elimina también las FK, los triggers y las vistas que dependan de ellas,
--    así el orden de borrado no importa.

-- Módulo A (Stephany Trias)
DROP TABLE IF EXISTS evaluacion, visita, recorrido, anclaje_ra, se_celebra_en, evento,
                     clasifica_hito, hito_horario_visita, categoria, hito, parroquia,
                     municipio, estado CASCADE;

-- Módulo B (Aaron Rojas)
DROP TABLE IF EXISTS notificacion, gestiona, prorroga, incidencia, cercana_a, asociada_a,
                     transita, etapa, parada, tramo_modo_permitido, tramo, nodo_vial, via,
                     clasifica_ruta, ruta_dinamica_preferencia, ruta_dinamica, ruta_fija,
                     ruta CASCADE;

-- Módulo C (Nadibeth Buiz)
DROP TABLE IF EXISTS credencial, incluye_servicio, incluye_hito, experiencia, servicio,
                     adscrito_a, guia_especialidad, guia_idioma, guia, comercio,
                     visitante_accesibilidad, visitante, funcionario, institucion,
                     usuario CASCADE;

-- 2. Extensión pgcrypto: hash bcrypt de contraseñas (crypt + gen_salt('bf')).
--    En Supabase ya viene instalada en el esquema «extensions»; IF NOT EXISTS evita el error.
CREATE SCHEMA IF NOT EXISTS extensions;
CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;

-- 3. Zona horaria de Venezuela (VET, UTC-4).
--    Todas las fechas y horas se guardan como TIMESTAMP sin zona: la plataforma opera
--    en un solo huso y así el canje de una credencial se compara directo contra un
--    horario TIME local, sin conversiones.
-- En Supabase el rol postgres puede no ser dueño de la base: si ALTER DATABASE no está
-- permitido, se fija la zona en el rol actual y el script continúa sin detenerse.
DO $$
BEGIN
    EXECUTE 'ALTER DATABASE postgres SET timezone TO ''America/Caracas''';
EXCEPTION WHEN insufficient_privilege THEN
    EXECUTE 'ALTER ROLE CURRENT_USER SET timezone TO ''America/Caracas''';
    RAISE NOTICE 'Zona horaria fijada en el rol actual (sin permiso sobre la base).';
END $$;
SET TIME ZONE 'America/Caracas';