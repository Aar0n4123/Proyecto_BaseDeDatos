package com.universidad.backend.moduloc;

import java.util.List;
import java.util.Map;

import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * REQ-C-01 · Inicio de sesión · Autoría: Nadibeth Buiz
 *
 * El actor se identifica con su identificador natural y su contraseña:
 *   visitante   → id1 = tipo de documento, id2 = número de documento
 *   guía        → id1 = número RTN,        id2 = código de licencia
 *   comercio    → id1 = RIF
 *   institución → id1 = RIF
 *   funcionario → id1 = cédula
 *
 * La contraseña NO se compara en Java: se llama a fn_autenticar (04c), que la verifica
 * dentro de la base con bcrypt (crypt). Java nunca ve ni guarda el hash.
 * La consulta va parametrizada con «?», así que no hay inyección SQL.
 *
 * Pendiente de Aaron (Spring Security, Diseño de seguridad, capa 1): emitir un token con
 * expiración a partir de esta respuesta y exigir el rol en cada endpoint.
 */
@RestController
@RequestMapping("/api/auth")
public class AuthController {

    private static final List<String> TIPOS = List.of("visitante", "guia", "comercio", "institucion", "funcionario");

    private final JdbcTemplate jdbc;

    public AuthController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public record SolicitudLogin(String tipoActor, String id1, String id2, String clave) { }

    @PostMapping("/login")
    public ResponseEntity<Map<String, Object>> login(@RequestBody SolicitudLogin s) {
        if (s.tipoActor() == null || !TIPOS.contains(s.tipoActor())) {
            throw new IllegalArgumentException("Tipo de actor no válido.");
        }
        if (s.id1() == null || s.id1().isBlank() || s.clave() == null || s.clave().isBlank()) {
            throw new IllegalArgumentException("Escribe tu identificador y tu contraseña.");
        }
        Integer idUsuario = jdbc.queryForObject(
                "SELECT fn_autenticar(?, ?, ?, ?)", Integer.class,
                s.tipoActor(), s.clave(), s.id1().trim(), s.id2() == null ? null : s.id2().trim());
        if (idUsuario == null) {
            // Mismo mensaje para «no existe» y «clave incorrecta»: no se revela qué cuentas existen.
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED)
                    .body(Map.of("error", "Identificador o contraseña incorrectos."));
        }
        Map<String, Object> usuario = jdbc.queryForMap(
                "SELECT IdUsuario, TipoActor, Identificador, Nombre FROM v_usuario_actor WHERE IdUsuario = ?",
                idUsuario);
        return ResponseEntity.ok(Filas.normalizar(usuario));
    }
}
