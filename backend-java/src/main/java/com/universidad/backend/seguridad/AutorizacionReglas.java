package com.universidad.backend.seguridad;

import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

import jakarta.servlet.http.HttpServletRequest;

/**
 * Matriz de autorización de la Capa 1 (por endpoint, rol y titularidad) · Autoría: Aaron Rojas
 *
 * Refuerza en Spring Boot la misma matriz implementada en PostgreSQL (07_seguridad.sql):
 *   · Cada endpoint exige su rol.
 *   · Ningún usuario puede consultar ni alterar datos de otro cambiando el ID, RIF o cédula en la URL.
 *   · rol_auditor SOLO puede acceder a /api/auth/yo y /api/auditoria/**.
 */
public final class AutorizacionReglas {

    private static final Pattern VISITANTE_ID   = Pattern.compile("^/api/c/visitantes/(\\d+)(?:/.*)?$");
    private static final Pattern USUARIO_ID     = Pattern.compile("^/api/c/usuarios/(\\d+)/([^/]+)(?:/.*)?$");
    private static final Pattern OFERENTE_ID    = Pattern.compile("^/api/c/oferentes/(\\d+)(?:/.*)?$");
    private static final Pattern INSTITUCION    = Pattern.compile("^/api/c/instituciones/([^/]+)(?:/.*)?$");
    private static final Pattern FUNCIONARIO    = Pattern.compile("^/api/c/funcionarios/([^/]+)(?:/([^/]+))?$");
    private static final Pattern COMERCIO_RIF   = Pattern.compile("^/api/c/comercios/([^/]+)$");
    private static final Pattern GUIA_CLAVE     = Pattern.compile("^/api/c/guias/([^/]+)/([^/]+)(?:/([^/]+))?$");
    private static final Pattern INCIDENCIA_ACC = Pattern.compile("^/api/c/incidencias/\\d+/(confirmar|descartar|prorroga|cerrar)$");
    private static final Pattern VISTA_C        = Pattern.compile("^/api/c/vistas/([^/]+)$");
    private static final Pattern REPORTE_C      = Pattern.compile("^/api/c/reportes/([^/]+)(?:/.*)?$");

    private static final Pattern INCIDENCIA_B_ACC = Pattern.compile("^/api/incidencias/\\d+/(confirmar|descartar|prorroga|prorrogas|cerrar)$");
    private static final Pattern NOTIF_B_LEER     = Pattern.compile("^/api/notificaciones/(?:leer-todas|\\d+/leer)$");

    private static final String[] ROLES_OPERATIVOS = {
            "admin", "visitante", "guia", "comercio", "institucion", "funcionario"
    };

    private AutorizacionReglas() { }

    public static boolean esPublica(HttpServletRequest req) {
        String ruta = req.getRequestURI();
        String metodo = req.getMethod();
        if ("OPTIONS".equalsIgnoreCase(metodo)) return true;
        if ("POST".equalsIgnoreCase(metodo) && "/api/auth/login".equals(ruta)) return true;
        if (ruta.startsWith("/api/publico/")) return true;
        return !ruta.startsWith("/api/");
    }

    public static void verificar(HttpServletRequest req, SesionActual s) {
        String ruta = req.getRequestURI();
        String metodo = req.getMethod().toUpperCase();

        // Sesión actual: disponible para cualquiera autenticado
        if ("/api/auth/yo".equals(ruta) || "/api/auth/logout".equals(ruta)) {
            return;
        }

        // Bitácora de auditoría: EXCLUSIVA para administrador y auditor
        if (ruta.startsWith("/api/auditoria/")) {
            exigirRol(s, "Solo el administrador y el auditor pueden consultar la bitácora de auditoría.", "admin", "auditor");
            if (!"GET".equals(metodo)) {
                throw ErrorSeguridad.prohibido("La bitácora de auditoría es de solo lectura.");
            }
            return;
        }

        // El auditor NO tiene acceso a ningún endpoint fuera de /api/auth/yo y /api/auditoria/**
        if (s.esRol("auditor")) {
            throw ErrorSeguridad.prohibido("El rol auditor solo tiene permiso para consultar la bitácora de auditoría.");
        }

        // Endpoints del Módulo C (/api/c/**)
        if (ruta.startsWith("/api/c/")) {
            verificarModuloC(metodo, ruta, s);
            return;
        }

        // Endpoints del Módulo B (/api/b/** y alias directos /api/red-vial, /api/paradas, /api/rutas,
        // /api/incidencias, /api/notificaciones, /api/consultas, /api/reportes)
        String rutaNormalizada = ruta.startsWith("/api/b/")
                ? "/api/" + ruta.substring("/api/b/".length())
                : ruta;
        if (esRutaModuloB(rutaNormalizada)) {
            verificarModuloB(req, metodo, rutaNormalizada, s);
            return;
        }

        // Endpoints futuros de Módulo A: exigen sesión válida (nunca auditor) y PostgreSQL aplica SET ROLE + RLS.
    }

    private static boolean esRutaModuloB(String ruta) {
        return coincidePrefijo(ruta, "/api/red-vial")
                || coincidePrefijo(ruta, "/api/paradas")
                || coincidePrefijo(ruta, "/api/rutas")
                || coincidePrefijo(ruta, "/api/incidencias")
                || coincidePrefijo(ruta, "/api/notificaciones")
                || coincidePrefijo(ruta, "/api/consultas")
                || coincidePrefijo(ruta, "/api/reportes")
                || "/api/catalogos".equals(ruta);
    }

    private static boolean coincidePrefijo(String ruta, String prefijo) {
        return ruta.equals(prefijo) || ruta.startsWith(prefijo + "/");
    }

    private static void verificarModuloB(HttpServletRequest req, String metodo, String ruta, SesionActual s) {
        // 1. REQ-B-01 · Red vial (nodos, vías y tramos): lectura general, escritura exclusiva de admin
        if (coincidePrefijo(ruta, "/api/red-vial")) {
            if ("GET".equals(metodo)) {
                exigirRol(s, "No tienes permiso para consultar la red vial.", ROLES_OPERATIVOS);
            } else if ("POST".equals(metodo) || "PUT".equals(metodo) || "DELETE".equals(metodo)) {
                exigirRol(s, "REQ-B-01: solo el administrador puede crear, modificar o eliminar elementos de la red vial.", "admin");
            } else {
                throw ErrorSeguridad.prohibido("Operación no permitida sobre la red vial.");
            }
            return;
        }

        // 2. REQ-B-02 · Paradas de transporte: lectura general, escritura exclusiva de admin
        if (coincidePrefijo(ruta, "/api/paradas")) {
            if ("GET".equals(metodo)) {
                exigirRol(s, "No tienes permiso para consultar paradas de transporte.", ROLES_OPERATIVOS);
            } else if ("POST".equals(metodo) || "PUT".equals(metodo) || "DELETE".equals(metodo)) {
                exigirRol(s, "REQ-B-02: solo el administrador puede crear, modificar o eliminar paradas de transporte.", "admin");
            } else {
                throw ErrorSeguridad.prohibido("Operación no permitida sobre paradas.");
            }
            return;
        }

        // 3. REQ-B-03..05, VA-B-02 y VA-B-03 · Rutas fijas, rutas dinámicas, etapas y calculadora
        if (coincidePrefijo(ruta, "/api/rutas")) {
            if ("GET".equals(metodo)) {
                exigirRol(s, "No tienes permiso para consultar rutas.", ROLES_OPERATIVOS);
                return;
            }
            if ("/api/rutas/fijas".equals(ruta) && ("POST".equals(metodo) || "PUT".equals(metodo) || "DELETE".equals(metodo))) {
                exigirRol(s, "REQ-B-03: solo el administrador puede crear, modificar o eliminar rutas fijas.", "admin");
                return;
            }
            if ("/api/rutas/dinamicas".equals(ruta) && ("POST".equals(metodo) || "PUT".equals(metodo) || "DELETE".equals(metodo))) {
                exigirRol(s, "REQ-B-04: solo un visitante puede crear, modificar o eliminar sus rutas dinámicas.", "visitante");
                return;
            }
            if ("/api/rutas/etapas".equals(ruta) && "PUT".equals(metodo)) {
                exigirRol(s, "REQ-B-05: solo el administrador (en rutas fijas) o el visitante creador (en sus rutas dinámicas) pueden editar etapas.",
                        "admin", "visitante");
                return;
            }
            throw ErrorSeguridad.prohibido("Operación no permitida sobre rutas.");
        }

        // 4. REQ-B-06..08 · Incidencias, gestión y prórrogas (sin borrado físico)
        if (coincidePrefijo(ruta, "/api/incidencias")) {
            if ("DELETE".equals(metodo)) {
                throw ErrorSeguridad.prohibido("REQ-B-06 / REQ-B-08: el historial de incidencias y prórrogas no admite eliminación física.");
            }
            if ("GET".equals(metodo)) {
                exigirRol(s, "No tienes permiso para consultar incidencias.", ROLES_OPERATIVOS);
                return;
            }
            if ("POST".equals(metodo) && "/api/incidencias".equals(ruta)) {
                exigirRol(s, "RR-B-10: solo visitantes, guías y funcionarios pueden reportar incidencias.",
                        "visitante", "guia", "funcionario");
                return;
            }
            if ("POST".equals(metodo) && INCIDENCIA_B_ACC.matcher(ruta).matches()) {
                exigirRol(s, "REQ-B-07 / REQ-B-08: solo los funcionarios pueden validar, descartar, prorrogar o cerrar incidencias.",
                        "funcionario");
                return;
            }
            throw ErrorSeguridad.prohibido("Operación no autorizada sobre incidencias.");
        }

        // 5. VA-B-01 · Notificaciones por usuario (verifica titularidad si se envía idUsuario)
        if (coincidePrefijo(ruta, "/api/notificaciones")) {
            exigirRol(s, "No tienes permiso para acceder al centro de notificaciones.", ROLES_OPERATIVOS);
            String idParam = req.getParameter("idUsuario");
            if (idParam != null && !idParam.isBlank()) {
                try {
                    exigirMismoId(s, Integer.parseInt(idParam.trim()));
                } catch (NumberFormatException e) {
                    throw new IllegalArgumentException("El parámetro «idUsuario» debe ser numérico.");
                }
            }
            if ("GET".equals(metodo) && ("/api/notificaciones".equals(ruta) || "/api/notificaciones/resumen".equals(ruta))) {
                return;
            }
            if (("POST".equals(metodo) || "PUT".equals(metodo)) && NOTIF_B_LEER.matcher(ruta).matches()) {
                return;
            }
            throw ErrorSeguridad.prohibido("Operación no permitida sobre notificaciones.");
        }

        // 6. CON-02, CON-03, CON-06 y catálogos del Módulo B (solo lectura)
        if (coincidePrefijo(ruta, "/api/consultas") || "/api/catalogos".equals(ruta)) {
            if (!"GET".equals(metodo)) {
                throw ErrorSeguridad.prohibido("Las consultas y catálogos del Módulo B son de solo lectura.");
            }
            exigirRol(s, "No tienes permiso para ejecutar consultas del Módulo B.", ROLES_OPERATIVOS);
            return;
        }

        // 7. REP-B-01..04 · Reportes estratégicos del Módulo B (solo lectura para roles autorizados)
        if (coincidePrefijo(ruta, "/api/reportes")) {
            if (!"GET".equals(metodo)) {
                throw ErrorSeguridad.prohibido("Los reportes estratégicos del Módulo B son de solo lectura.");
            }
            exigirRol(s, "Los reportes estratégicos del Módulo B están restringidos a administrador, instituciones, funcionarios y guías.",
                    "admin", "institucion", "funcionario", "guia");
        }
    }

    private static void verificarModuloC(String metodo, String ruta, SesionActual s) {
        Matcher m;

        // 1. Vistas de Módulo C
        m = VISTA_C.matcher(ruta);
        if (m.matches()) {
            String vista = decodificar(m.group(1));
            switch (vista) {
                case "usuarios", "visitantes", "instituciones" ->
                        exigirRol(s, "No tienes permiso para ver la vista «" + vista + "».", "admin", "institucion", "funcionario");
                default ->
                        exigirRol(s, "No tienes permiso para ver esta vista.", "admin", "visitante", "guia", "comercio", "institucion", "funcionario");
            }
            return;
        }

        // 2. Reportes de Módulo C
        m = REPORTE_C.matcher(ruta);
        if (m.matches()) {
            String rep = decodificar(m.group(1));
            switch (rep) {
                case "rep-c-01" -> exigirRol(s, "REP-C-01 está restringido a instituciones, funcionarios y administrador.", "admin", "institucion", "funcionario");
                case "rep-c-02" -> exigirRol(s, "REP-C-02 está restringido a instituciones, comercios, guías y administrador.", "admin", "institucion", "comercio", "guia");
                case "rep-c-03" -> exigirRol(s, "REP-C-03 está restringido a visitantes, instituciones, guías y administrador.", "admin", "visitante", "institucion", "guia");
                case "rep-c-04" -> exigirRol(s, "REP-C-04 está restringido a instituciones y administrador.", "admin", "institucion");
                case "rep-c-05" -> exigirRol(s, "REP-C-05 está restringido a comercios, guías, instituciones y administrador.", "admin", "comercio", "guia", "institucion");
                default -> exigirRol(s, "Reporte no autorizado.", "admin", "institucion");
            }
            return;
        }

        // 3. Visitante propio (/api/c/visitantes/{idUsuario}/...)
        m = VISITANTE_ID.matcher(ruta);
        if (m.matches()) {
            exigirRol(s, "Esta operación corresponde al perfil de un visitante.", "visitante", "admin");
            exigirMismoId(s, Integer.parseInt(m.group(1)));
            return;
        }

        // 4. Recursos por /api/c/usuarios/{idUsuario}/...
        m = USUARIO_ID.matcher(ruta);
        if (m.matches()) {
            int idRuta = Integer.parseInt(m.group(1));
            String recurso = m.group(2);
            switch (recurso) {
                case "credenciales", "experiencias-sugeridas" ->
                        exigirRol(s, "Este recurso es exclusivo de visitantes.", "visitante", "admin");
                case "credenciales-del-dia" ->
                        exigirRol(s, "Solo comercios y guías validan credenciales.", "comercio", "guia", "admin");
                case "servicios" ->
                        exigirRol(s, "Solo oferentes pueden consultar sus servicios.", "comercio", "guia", "institucion", "admin");
                case "clave", "notificaciones" ->
                        exigirRol(s, "Sesión requerida.", "visitante", "guia", "comercio", "institucion", "funcionario", "admin");
                default -> throw ErrorSeguridad.prohibido("Recurso de usuario no autorizado.");
            }
            exigirMismoId(s, idRuta);
            return;
        }

        // 5. Panel de oferente (/api/c/oferentes/{idUsuario}/...)
        m = OFERENTE_ID.matcher(ruta);
        if (m.matches()) {
            exigirRol(s, "Solo comercios, guías e instituciones tienen panel de oferente.", "comercio", "guia", "institucion", "admin");
            exigirMismoId(s, Integer.parseInt(m.group(1)));
            return;
        }

        // 6. Servicios CRUD
        if (ruta.equals("/api/c/servicios") || ruta.startsWith("/api/c/servicios/")) {
            exigirRol(s, "Solo comercios, guías e instituciones gestionan servicios.", "comercio", "guia", "institucion", "admin");
            return;
        }

        // 7. Experiencias creación
        if ("POST".equals(metodo) && "/api/c/experiencias".equals(ruta)) {
            exigirRol(s, "Solo comercios y guías pueden crear experiencias promocionales.", "comercio", "guia", "admin");
            return;
        }

        // 8. Credenciales
        if ("POST".equals(metodo) && "/api/c/credenciales".equals(ruta)) {
            exigirRol(s, "Solo un visitante puede emitir credenciales.", "visitante");
            return;
        }
        if ("POST".equals(metodo) && ruta.matches("^/api/c/credenciales/[^/]+/canjear$")) {
            exigirRol(s, "Solo comercios y guías pueden canjear credenciales.", "comercio", "guia");
            return;
        }
        if ("POST".equals(metodo) && ruta.matches("^/api/c/credenciales/[^/]+/cancelar$")) {
            exigirRol(s, "Solo un visitante puede cancelar sus credenciales.", "visitante");
            return;
        }

        // 9. Instituciones (/api/c/instituciones/{rif}/...)
        m = INSTITUCION.matcher(ruta);
        if (m.matches()) {
            String rif = decodificar(m.group(1));
            exigirRol(s, "Solo la institución titular puede gestionar sus datos y funcionarios.", "institucion", "admin");
            if (!s.esRol("admin") && !rif.equalsIgnoreCase(s.identificador())) {
                throw ErrorSeguridad.prohibido("No puedes acceder ni modificar datos de otra institución.");
            }
            return;
        }

        // 10. Funcionarios (/api/c/funcionarios/{cedula}/...)
        m = FUNCIONARIO.matcher(ruta);
        if (m.matches()) {
            String cedula = decodificar(m.group(1));
            String sub = m.group(2);
            if ("bandeja".equals(sub) || "bandeja-detalle".equals(sub) || "ficha".equals(sub)) {
                exigirRol(s, "Esta sección es exclusiva del funcionario.", "funcionario", "admin");
                if (!s.esRol("admin") && !cedula.equalsIgnoreCase(s.identificador())) {
                    throw ErrorSeguridad.prohibido("Solo puedes consultar tu propia bandeja y ficha.");
                }
            } else if ("PUT".equals(metodo)) {
                exigirRol(s, "Solo la institución o el propio funcionario puede editar estos datos.", "institucion", "funcionario", "admin");
                if (s.esRol("funcionario") && !cedula.equalsIgnoreCase(s.identificador())) {
                    throw ErrorSeguridad.prohibido("Solo puedes editar tu propia ficha de funcionario.");
                }
            } else if ("DELETE".equals(metodo)) {
                exigirRol(s, "Solo una institución puede dar de baja a sus funcionarios.", "institucion", "admin");
            }
            return;
        }

        // 11. Gestión de incidencias por funcionario
        m = INCIDENCIA_ACC.matcher(ruta);
        if (m.matches()) {
            exigirRol(s, "Solo los funcionarios pueden confirmar, descartar, prorrogar o cerrar incidencias.", "funcionario");
            return;
        }

        // 12. Edición propia de comercio
        m = COMERCIO_RIF.matcher(ruta);
        if (m.matches() && "PUT".equals(metodo)) {
            String rif = decodificar(m.group(1));
            exigirRol(s, "Solo el comercio titular puede actualizar su ficha.", "comercio", "admin");
            if (!s.esRol("admin") && !rif.equalsIgnoreCase(s.identificador())) {
                throw ErrorSeguridad.prohibido("No puedes editar la ficha de otro comercio.");
            }
            return;
        }

        // 13. Edición propia de guía (ficha es lectura pública para actores autenticados)
        m = GUIA_CLAVE.matcher(ruta);
        if (m.matches() && "PUT".equals(metodo) && m.group(3) == null) {
            String clave = decodificar(m.group(1)) + " / " + decodificar(m.group(2));
            exigirRol(s, "Solo el guía titular puede actualizar su ficha.", "guia", "admin");
            if (!s.esRol("admin") && !clave.equalsIgnoreCase(s.identificador())) {
                throw ErrorSeguridad.prohibido("No puedes editar la ficha de otro guía.");
            }
        }
    }

    private static void exigirRol(SesionActual s, String mensaje, String... permitidos) {
        if (!s.esRol(permitidos)) {
            throw ErrorSeguridad.prohibido(mensaje);
        }
    }

    private static void exigirMismoId(SesionActual s, int idSolicitado) {
        if (!s.esRol("admin") && (s.idUsuario() == null || s.idUsuario() != idSolicitado)) {
            throw ErrorSeguridad.prohibido("No tienes permiso para acceder a los datos de otro usuario.");
        }
    }

    private static String decodificar(String valor) {
        return URLDecoder.decode(valor, StandardCharsets.UTF_8);
    }
}
