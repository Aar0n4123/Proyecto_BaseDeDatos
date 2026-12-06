package com.universidad.backend.seguridad;

import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.time.Instant;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.Map;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;

/**
 * Emisión y validación de tokens JWT (HS256 · RFC 7519) · Autoría: Aaron Rojas
 *
 * Implementado con criptografía estándar de Java 21 (HmacSHA256) y comparación en
 * tiempo constante. Expiración por defecto: 8 horas (Capa 1 del diseño de seguridad).
 */
@Service
public class JwtServicio {

    private static final String ALG = "HmacSHA256";
    private static final Base64.Encoder B64_ENC = Base64.getUrlEncoder().withoutPadding();
    private static final Base64.Decoder B64_DEC = Base64.getUrlDecoder();
    private static final TypeReference<Map<String, Object>> TIPO_MAPA = new TypeReference<>() { };

    private final byte[] claveSecreta;
    private final long expiracionSegundos;
    private final ObjectMapper mapper;

    public JwtServicio(
            @Value("${app.seguridad.jwt.secreto:RutasVenezuela-UCAB-2026-ClaveSecreta-Minimo32Bytes-CambiarEnProd!}") String secreto,
            @Value("${app.seguridad.jwt.expiracion-horas:8}") long expiracionHoras,
            ObjectMapper mapper) {
        if (secreto == null || secreto.length() < 32) {
            throw new IllegalStateException("app.seguridad.jwt.secreto debe tener al menos 32 caracteres.");
        }
        this.claveSecreta = secreto.getBytes(StandardCharsets.UTF_8);
        this.expiracionSegundos = Math.max(1, expiracionHoras) * 3600L;
        this.mapper = mapper;
    }

    public record TokenEmitido(String token, long expiraEn) { }

    /** Genera un JWT firmado con el id, tipo de actor, rol BD, identificador y expiración (8 h). */
    public TokenEmitido emitir(Integer idUsuario, String tipoActor, String rolBd, String identificador, String nombre) {
        if (rolBd == null || !SesionActual.ROLES_BD_VALIDOS.contains(rolBd)) {
            throw new IllegalArgumentException("Rol de base de datos no permitido: " + rolBd);
        }
        long ahora = Instant.now().getEpochSecond();
        long exp = ahora + expiracionSegundos;

        Map<String, Object> header = Map.of("alg", "HS256", "typ", "JWT");
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("sub", tipoActor + ":" + idUsuario);
        payload.put("idUsuario", idUsuario);
        payload.put("tipoActor", tipoActor);
        payload.put("rolBd", rolBd);
        payload.put("identificador", identificador);
        payload.put("nombre", nombre);
        payload.put("iat", ahora);
        payload.put("exp", exp);

        String h = codificarJson(header);
        String p = codificarJson(payload);
        String datos = h + "." + p;
        String firma = B64_ENC.encodeToString(firmar(datos));
        return new TokenEmitido(datos + "." + firma, exp);
    }

    /** Verifica firma HS256, estructura, expiración y lista blanca del rol BD. */
    public SesionActual verificar(String token, String ipCliente) {
        if (token == null || token.isBlank()) {
            throw ErrorSeguridad.noAutenticado("Falta el token de autenticación.");
        }
        String[] partes = token.split("\\.");
        if (partes.length != 3) {
            throw ErrorSeguridad.noAutenticado("Token de sesión inválido.");
        }
        String datos = partes[0] + "." + partes[1];
        byte[] firmaRecibida;
        try {
            firmaRecibida = B64_DEC.decode(partes[2]);
        } catch (IllegalArgumentException e) {
            throw ErrorSeguridad.noAutenticado("Firma de token malformada.");
        }
        byte[] firmaEsperada = firmar(datos);
        if (!MessageDigest.isEqual(firmaEsperada, firmaRecibida)) {
            throw ErrorSeguridad.noAutenticado("Token de sesión inválido o alterado.");
        }

        Map<String, Object> header = decodificarJson(partes[0]);
        if (!"HS256".equals(header.get("alg"))) {
            throw ErrorSeguridad.noAutenticado("Algoritmo de token no soportado.");
        }

        Map<String, Object> claims = decodificarJson(partes[1]);
        long exp = aLong(claims.get("exp"));
        long ahora = Instant.now().getEpochSecond();
        if (exp <= ahora) {
            throw ErrorSeguridad.noAutenticado("Tu sesión expiró (límite de 8 horas). Inicia sesión nuevamente.");
        }

        Integer idUsuario = aEntero(claims.get("idUsuario"));
        String tipoActor = aTexto(claims.get("tipoActor"));
        String rolBd = aTexto(claims.get("rolBd"));
        String identificador = aTexto(claims.get("identificador"));
        String nombre = aTexto(claims.get("nombre"));

        if (idUsuario == null || tipoActor == null || rolBd == null
                || !SesionActual.ROLES_BD_VALIDOS.contains(rolBd)
                || !rolBd.equals(SesionActual.rolBdDeActor(tipoActor))) {
            throw ErrorSeguridad.noAutenticado("Token con reclamaciones de rol inválidas.");
        }

        return new SesionActual(idUsuario, tipoActor, rolBd, identificador, nombre, ipCliente, exp);
    }

    private String codificarJson(Map<String, Object> mapa) {
        try {
            byte[] json = mapper.writeValueAsBytes(mapa);
            return B64_ENC.encodeToString(json);
        } catch (Exception e) {
            throw new IllegalStateException("No se pudo serializar el token JWT.", e);
        }
    }

    private Map<String, Object> decodificarJson(String b64) {
        try {
            byte[] json = B64_DEC.decode(b64);
            return mapper.readValue(json, TIPO_MAPA);
        } catch (Exception e) {
            throw ErrorSeguridad.noAutenticado("Contenido de token inválido.");
        }
    }

    private byte[] firmar(String datos) {
        try {
            Mac mac = Mac.getInstance(ALG);
            mac.init(new SecretKeySpec(claveSecreta, ALG));
            return mac.doFinal(datos.getBytes(StandardCharsets.UTF_8));
        } catch (GeneralSecurityException e) {
            throw new IllegalStateException("Error criptográfico al firmar JWT.", e);
        }
    }

    private static long aLong(Object o) {
        if (o instanceof Number n) return n.longValue();
        try { return o == null ? 0L : Long.parseLong(String.valueOf(o)); } catch (NumberFormatException e) { return 0L; }
    }

    private static Integer aEntero(Object o) {
        if (o instanceof Number n) return n.intValue();
        try { return o == null ? null : Integer.valueOf(String.valueOf(o)); } catch (NumberFormatException e) { return null; }
    }

    private static String aTexto(Object o) {
        return o == null ? null : String.valueOf(o);
    }
}
