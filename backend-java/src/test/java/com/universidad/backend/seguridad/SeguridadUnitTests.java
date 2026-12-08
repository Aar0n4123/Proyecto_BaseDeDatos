package com.universidad.backend.seguridad;

import static org.junit.jupiter.api.Assertions.*;

import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;

import tools.jackson.databind.ObjectMapper;

class SeguridadUnitTests {

    private final JwtServicio jwt = new JwtServicio(
            "ClaveDePruebaSeguraParaTestsUnitarios2026!XYZ", 8, new ObjectMapper());

    @Test
    void emitirYVerificarTokenValido() {
        JwtServicio.TokenEmitido emitido = jwt.emitir(42, "visitante", "rol_visitante", "cédula V-18765432", "María Pérez");
        assertNotNull(emitido.token());
        assertEquals(3, emitido.token().split("\\.").length);

        SesionActual sesion = jwt.verificar(emitido.token(), "127.0.0.1");
        assertEquals(42, sesion.idUsuario());
        assertEquals("visitante", sesion.tipoActor());
        assertEquals("rol_visitante", sesion.rolBd());
        assertEquals("cédula V-18765432", sesion.identificador());
        assertEquals("127.0.0.1", sesion.ipCliente());
    }

    @Test
    void rechazaTokenAlterado() {
        JwtServicio.TokenEmitido emitido = jwt.emitir(1, "admin", "rol_admin", "admin", "Admin");
        String alterado = emitido.token().substring(0, emitido.token().length() - 3) + "AAA";
        assertThrows(ErrorSeguridad.class, () -> jwt.verificar(alterado, "127.0.0.1"));
    }

    @Test
    void auditorSoloAccedeABitacora() {
        SesionActual auditor = new SesionActual(2, "auditor", "rol_auditor", "auditor", "Auditor", "127.0.0.1", Long.MAX_VALUE);

        MockHttpServletRequest getBitacora = new MockHttpServletRequest("GET", "/api/auditoria/bitacora");
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(getBitacora, auditor));

        MockHttpServletRequest postBitacora = new MockHttpServletRequest("POST", "/api/auditoria/bitacora");
        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(postBitacora, auditor));

        MockHttpServletRequest getServicios = new MockHttpServletRequest("GET", "/api/c/vistas/servicios");
        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(getServicios, auditor));
    }

    @Test
    void visitanteNoAccedeAOtroVisitanteNiABitacora() {
        SesionActual v10 = new SesionActual(10, "visitante", "rol_visitante", "cédula V-10000001", "Ana", "127.0.0.1", Long.MAX_VALUE);

        MockHttpServletRequest propio = new MockHttpServletRequest("GET", "/api/c/visitantes/10/perfil");
        assertDoesNotThrow(() -> AutorizacionReglas.verificar(propio, v10));

        MockHttpServletRequest ajeno = new MockHttpServletRequest("GET", "/api/c/visitantes/99/perfil");
        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(ajeno, v10));

        MockHttpServletRequest bitacora = new MockHttpServletRequest("GET", "/api/auditoria/bitacora");
        assertThrows(ErrorSeguridad.class, () -> AutorizacionReglas.verificar(bitacora, v10));
    }

    @Test
    void ordenBitacoraUsaListaBlanca() {
        assertEquals(" ORDER BY FechaHora DESC NULLS LAST, IdBitacora DESC",
                AuditoriaController.construirClausulaOrden(null, null));
        assertEquals(" ORDER BY TablaAfectada ASC NULLS LAST, IdBitacora ASC",
                AuditoriaController.construirClausulaOrden("tablaafectada", "asc"));
        assertEquals(" ORDER BY IdBitacora ASC",
                AuditoriaController.construirClausulaOrden("idbitacora", "ASC"));
        // Rechaza cualquier intento de inyección volviendo al orden por defecto seguro
        assertEquals(" ORDER BY FechaHora DESC NULLS LAST, IdBitacora DESC",
                AuditoriaController.construirClausulaOrden("FechaHora; DROP TABLE usuario--", "DESC; --"));
    }
}
