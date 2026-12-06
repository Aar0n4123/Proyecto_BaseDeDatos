package com.universidad.backend.seguridad;

/**
 * Almacenamiento por hilo de la sesión autenticada y la IP del cliente · Autoría: Aaron Rojas
 *
 * FiltroJwt lo establece al iniciar cada petición HTTP y lo limpia obligatoriamente en finally.
 */
public final class ContextoSeguridad {

    private static final ThreadLocal<SesionActual> SESION = new ThreadLocal<>();
    private static final ThreadLocal<String> IP_CLIENTE = new ThreadLocal<>();

    private ContextoSeguridad() { }

    public static void fijar(SesionActual sesion) {
        SESION.set(sesion);
        if (sesion != null && sesion.ipCliente() != null) {
            IP_CLIENTE.set(sesion.ipCliente());
        }
    }

    public static void fijarIp(String ip) {
        IP_CLIENTE.set(ip);
    }

    public static SesionActual actual() {
        return SESION.get();
    }

    public static String ipActual() {
        SesionActual s = SESION.get();
        if (s != null && s.ipCliente() != null) return s.ipCliente();
        return IP_CLIENTE.get();
    }

    public static SesionActual exigir() {
        SesionActual s = SESION.get();
        if (s == null) {
            throw ErrorSeguridad.noAutenticado("Debes iniciar sesión para realizar esta operación.");
        }
        return s;
    }

    public static void limpiar() {
        SESION.remove();
        IP_CLIENTE.remove();
    }
}
