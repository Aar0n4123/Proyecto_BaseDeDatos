package com.universidad.backend.modulob;

import static org.junit.jupiter.api.Assertions.*;

import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;

import com.universidad.backend.seguridad.AutorizacionReglas;
import com.universidad.backend.seguridad.ErrorSeguridad;
import com.universidad.backend.seguridad.SesionActual;

/**
 * Pruebas unitarias de autorización y validaciones del Módulo B (Fase 6) · Autoría: Aaron Rojas
 */
class ModuloBUnitTests {

    private static SesionActual sesion(int id, String actor, String identificador) {
        return new SesionActual(id, actor, "rol_" + actor, identificador, actor, "127.0.0.1", Long.MAX_VALUE);
    }

    private final SesionActual admin       = sesion(1, "admin", "admin");
    private final SesionActual auditor     = sesion(2, "auditor", "auditor");
    private final SesionActual visitante   = sesion(10, "visitante", "cédula V-20123456");
    private final SesionActual guia        = sesion(20, "guia", "RTN-001 / LIC-001");
    private final SesionActual comercio    = sesion(30, "comercio", "J-12345678-9");
    private final SesionActual institucion = sesion(40, "institucion", "G-20000001-0");
    private final SesionActual funcionario = sesion(50, "funcionario", "V-15000001");

    @Test
    void redVialYParadasSoloAdminEscribeTodosOperativosLeen() {
        // Lectura permitida a actores operativos y admin (tanto /api/... como /api/b/...)
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("GET", "/api/red-vial/tramos"), visitante));
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("GET", "/api/b/paradas"), comercio));

        // Auditor bloqueado incluso en lectura
        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("GET", "/api/red-vial/tramos"), auditor));

        // Escritura exclusiva de admin
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/red-vial/nodos"), admin));
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/b/paradas"), admin));

        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/red-vial/vias"), funcionario));
        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("DELETE", "/api/b/paradas/PAR-01"), institucion));
    }

    @Test
    void rutasFijasAdminYRutasDinamicasVisitante() {
        // Rutas fijas: solo admin escribe
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/rutas/fijas"), admin));
        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/rutas/fijas"), visitante));

        // Rutas dinámicas: solo visitante escribe
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/b/rutas/dinamicas"), visitante));
        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/b/rutas/dinamicas"), admin));
        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("DELETE", "/api/rutas/dinamicas"), guia));

        // Etapas: admin o visitante
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("PUT", "/api/rutas/etapas"), admin));
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("PUT", "/api/b/rutas/etapas"), visitante));
        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("PUT", "/api/rutas/etapas"), comercio));

        // Calculadora y rutas accesibles: lectura abierta a roles operativos
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("GET", "/api/rutas/calculadora"), guia));
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("GET", "/api/b/rutas/accesibles"), visitante));
    }

    @Test
    void incidenciasRespetaRrb10YReqB06A08() {
        // RR-B-10: reportan visitante, guía y funcionario; comercio e institución NO
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/incidencias"), visitante));
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/b/incidencias"), guia));
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/incidencias"), funcionario));

        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/incidencias"), comercio));
        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/b/incidencias"), institucion));
        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/incidencias"), admin));

        // REQ-B-07 y REQ-B-08: confirmar, descartar, prorrogar y cerrar solo funcionario
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/incidencias/12/confirmar"), funcionario));
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/b/incidencias/12/prorrogas"), funcionario));
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/incidencias/12/cerrar"), funcionario));

        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/incidencias/12/confirmar"), institucion));
        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/incidencias/12/prorrogas"), visitante));

        // Prohibido el borrado físico (REQ-B-06)
        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("DELETE", "/api/incidencias/12"), admin));
        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("DELETE", "/api/b/incidencias/12"), funcionario));
    }

    @Test
    void notificacionesTitularidadReportesYConsultas() {
        // Notificaciones propias permitidas; consultar otro idUsuario bloqueado para no-admin
        MockHttpServletRequest propias = new MockHttpServletRequest("GET", "/api/notificaciones");
        propias.setParameter("idUsuario", "10");
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(propias, visitante));

        MockHttpServletRequest ajenas = new MockHttpServletRequest("GET", "/api/b/notificaciones");
        ajenas.setParameter("idUsuario", "99");
        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(ajenas, visitante));
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(ajenas, admin));

        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/notificaciones/5/leer"), comercio));
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/b/notificaciones/leer-todas"), guia));
        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("DELETE", "/api/notificaciones/5"), admin));

        // Consultas CON-02/03/06 y catálogos: solo GET para los 6 roles operativos
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("GET", "/api/consultas/con-02"), visitante));
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("GET", "/api/b/catalogos"), institucion));
        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("POST", "/api/consultas/con-03"), admin));

        // Reportes REP-B-01..04: admin, institucion, funcionario y guia; NO visitante ni comercio
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("GET", "/api/reportes/rep-b-01"), admin));
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("GET", "/api/b/reportes/rep-b-02"), institucion));
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("GET", "/api/reportes/rep-b-03"), funcionario));
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("GET", "/api/b/reportes/rep-b-04"), guia));

        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("GET", "/api/reportes/rep-b-01"), visitante));
        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(
                new MockHttpServletRequest("GET", "/api/b/reportes/rep-b-02"), comercio));

        // Lista blanca en ReportesBController
        ReportesBController repCtrl = new ReportesBController(null);
        assertThrows(IllegalArgumentException.class, () -> repCtrl.reporte("rep-b-99"));
        assertThrows(IllegalArgumentException.class, () -> repCtrl.reporte("v_rep_b01_incidencias_region; DROP TABLE ruta"));
    }
}
