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

        // Endpoints futuros de Módulo A y Módulo B: exigen sesión válida (nunca auditor).
        // Cada controlador de A y B afina sus reglas específicas y PostgreSQL aplica SET ROLE + RLS.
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
