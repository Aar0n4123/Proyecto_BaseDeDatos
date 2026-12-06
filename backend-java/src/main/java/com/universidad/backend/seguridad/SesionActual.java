package com.universidad.backend.seguridad;

import java.util.Set;

/**
 * Datos de la sesión autenticada extraídos del token JWT vigente · Autoría: Aaron Rojas
 *
 * Se propaga vía ThreadLocal durante la petición HTTP para:
 *   1. Verificar permisos por rol y titularidad en la Capa 1 (Spring).
 *   2. Ejecutar SET ROLE <rolBd> y set_config('app.*', ...) en la Capa 2 (PostgreSQL).
 *   3. Atribuir cada operación en la Capa 3 (bitacora_auditoria).
 */
public record SesionActual(
        Integer idUsuario,
        String tipoActor,
        String rolBd,
        String identificador,
        String nombre,
        String ipCliente,
        long expiraEn
) {
    /** Lista blanca estricta de los 7 roles funcionales de PostgreSQL (evita inyección en SET ROLE). */
    public static final Set<String> ROLES_BD_VALIDOS = Set.of(
            "rol_admin",
            "rol_visitante",
            "rol_guia",
            "rol_comercio",
            "rol_institucion",
            "rol_funcionario",
            "rol_auditor"
    );

    public boolean esRol(String... actores) {
        for (String a : actores) {
            if (a.equals(tipoActor)) return true;
        }
        return false;
    }

    public static String rolBdDeActor(String tipoActor) {
        if (tipoActor == null) return null;
        String rol = "rol_" + tipoActor.trim().toLowerCase();
        return ROLES_BD_VALIDOS.contains(rol) ? rol : null;
    }
}
