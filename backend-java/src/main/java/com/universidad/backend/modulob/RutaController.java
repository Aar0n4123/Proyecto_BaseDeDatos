package com.universidad.backend.modulob;

import static com.universidad.backend.modulob.ApoyoModuloB.*;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import com.universidad.backend.seguridad.ContextoSeguridad;
import com.universidad.backend.seguridad.ErrorSeguridad;
import com.universidad.backend.seguridad.SesionActual;

/**
 * REQ-B-03 (M-40), REQ-B-04 (M-41), REQ-B-05 (M-42), VA-B-02 y VA-B-03 (M-46) · Autoría: Aaron Rojas
 *
 * Gestión integral de rutas fijas y dinámicas, etapas ordenadas, tramos transitados,
 * calculadora dinámica etapa por etapa y buscador avanzado de accesibilidad:
 *   · Lectura desde v_ruta_resumen (security_invoker = true: respeta RLS de rutas dinámicas).
 *   · Rutas fijas (REQ-B-03): CRUD exclusivo de rol_admin.
 *   · Rutas dinámicas (REQ-B-04): CRUD exclusivo de rol_visitante sobre sus propias rutas.
 *   · Creación/edición en @Transactional respetando el orden exigido por RLS y evaluando
 *     los triggers diferidos RR-B-03, RR-B-04 y RR-B-05 (d) con «SET CONSTRAINTS ALL IMMEDIATE».
 */
@RestController
@RequestMapping({"/api/rutas", "/api/b/rutas"})
public class RutaController {

    private final JdbcTemplate jdbc;

    public RutaController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    // =================================================================== DTOs

    public record TramoTransitado(
            String codigoVia,
            Integer numeroTramo,
            Integer secuencia
    ) { }

    /**
     * Admite tanto «hito» anidado ({estado, municipio, parroquia, nombre}) como campos planos
     * (estadoHito, municipioHito, parroquiaHito, nombreHito), o bien «codigoParada» (RR-B-01).
     */
    public record SolicitudEtapa(
            Integer numeroOrden,
            Integer tiempoTraslado,
            Integer tiempoPermanencia,
            HitoClave hito,
            String estadoHito,
            String municipioHito,
            String parroquiaHito,
            String nombreHito,
            String codigoParada,
            List<TramoTransitado> tramos
    ) { }

    public record SolicitudRutaFija(
            String nombreEstado,
            String nombreMunicipio,
            String nombreRuta,
            String mejorHorarioInicio,
            String nivelDificultad,
            String expertoCurador,
            List<String> categorias,
            List<SolicitudEtapa> etapas
    ) { }

    public record SolicitudRutaDinamica(
            String nombreEstado,
            String nombreMunicipio,
            String nombreRuta,
            String mejorHorarioInicio,
            String nivelDificultad,
            List<String> preferenciasTransporte,
            List<String> categorias,
            List<SolicitudEtapa> etapas
    ) { }

    // =================================================================== LECTURA Y VALOR AGREGADO

    @GetMapping
    public List<Map<String, Object>> listar(
            @RequestParam(required = false) String tipo,
            @RequestParam(required = false) String estado,
            @RequestParam(required = false) String municipio,
            @RequestParam(required = false) String dificultad,
            @RequestParam(required = false) String categoria,
            @RequestParam(required = false) Boolean soloMias) {

        StringBuilder sql = new StringBuilder("SELECT * FROM v_ruta_resumen r WHERE 1=1 ");
        List<Object> params = new ArrayList<>();

        if (conTexto(tipo)) {
            String t = tipo.trim().toLowerCase();
            if ("dinamica".equals(t) || "dinámica".equals(t)) {
                sql.append(" AND r.TipoRuta = 'dinámica' ");
            } else {
                sql.append(" AND LOWER(r.TipoRuta) = LOWER(?) ");
                params.add(tipo.trim());
            }
        }
        if (conTexto(estado)) {
            sql.append(" AND LOWER(r.NombreEstado) = LOWER(?) ");
            params.add(estado.trim());
        }
        if (conTexto(municipio)) {
            sql.append(" AND LOWER(r.NombreMunicipio) = LOWER(?) ");
            params.add(municipio.trim());
        }
        if (conTexto(dificultad)) {
            sql.append(" AND LOWER(r.NivelDificultad) = LOWER(?) ");
            params.add(dificultad.trim());
        }
        if (conTexto(categoria)) {
            sql.append("""
                     AND EXISTS (
                         SELECT 1 FROM clasifica_ruta cr
                          WHERE (cr.EstadoRuta, cr.MunicipioRuta, cr.NombreRuta)
                              = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)
                            AND LOWER(cr.NombreCategoria) = LOWER(?)
                     )
                    """);
            params.add(categoria.trim());
        }
        if (Boolean.TRUE.equals(soloMias)) {
            SesionActual sesion = ContextoSeguridad.exigir();
            if (sesion.esRol("visitante")) {
                // Con RLS activa en ruta_dinamica, TipoRuta = 'dinámica' filtra exclusivamente las del visitante actual.
                sql.append(" AND r.TipoRuta = 'dinámica' ");
            }
        }

        sql.append(" ORDER BY r.NombreEstado, r.NombreMunicipio, r.NombreRuta");
        return filas(jdbc, sql.toString(), params.toArray());
    }

    @GetMapping("/detalle")
    public Map<String, Object> detalle(
            @RequestParam String estado,
            @RequestParam String municipio,
            @RequestParam String ruta) {

        String est = requerido(estado, "estado");
        String mun = requerido(municipio, "municipio");
        String nom = requerido(ruta, "ruta");

        Map<String, Object> resumen = fila(jdbc,
                "SELECT * FROM v_ruta_resumen WHERE (NombreEstado, NombreMunicipio, NombreRuta) = (?, ?, ?)",
                est, mun, nom);

        Map<String, Object> resp = new LinkedHashMap<>();
        resp.put("resumen", resumen);
        resp.put("categorias", jdbc.queryForList("""
                SELECT NombreCategoria FROM clasifica_ruta
                 WHERE (EstadoRuta, MunicipioRuta, NombreRuta) = (?, ?, ?)
                 ORDER BY NombreCategoria""", String.class, est, mun, nom));
        resp.put("preferenciasTransporte", jdbc.queryForList("""
                SELECT PreferenciaTransporte FROM ruta_dinamica_preferencia
                 WHERE (NombreEstado, NombreMunicipio, NombreRuta) = (?, ?, ?)
                 ORDER BY PreferenciaTransporte""", String.class, est, mun, nom));
        resp.put("etapas", consultarEtapasConTramos(est, mun, nom));
        resp.put("calculadora", filas(jdbc, "SELECT * FROM fn_vab02_calculadora_ruta(?, ?, ?)", est, mun, nom));
        return resp;
    }

    @GetMapping("/etapas")
    public List<Map<String, Object>> listarEtapas(
            @RequestParam String estado,
            @RequestParam String municipio,
            @RequestParam String ruta) {
        return consultarEtapasConTramos(
                requerido(estado, "estado"),
                requerido(municipio, "municipio"),
                requerido(ruta, "ruta"));
    }

    /** VA-B-02 (M-41 / M-42) · Calculadora dinámica de tiempo, distancia, desnivel y costo por etapa. */
    @GetMapping("/calculadora")
    public List<Map<String, Object>> calculadora(
            @RequestParam String estado,
            @RequestParam String municipio,
            @RequestParam String ruta) {
        return filas(jdbc,
                "SELECT * FROM fn_vab02_calculadora_ruta(?, ?, ?)",
                requerido(estado, "estado"),
                requerido(municipio, "municipio"),
                requerido(ruta, "ruta"));
    }

    /** VA-B-03 (M-46) · Búsqueda avanzada de rutas por equipamiento de paradas y accesibilidad vial. */
    @GetMapping("/accesibles")
    public List<Map<String, Object>> buscarAccesibles(
            @RequestParam(required = false) String estado,
            @RequestParam(required = false) String dificultad,
            @RequestParam(required = false) String modoPermitido,
            @RequestParam(defaultValue = "false") boolean soloTrazadoAccesible,
            @RequestParam(defaultValue = "false") boolean sinCierresTotales,
            @RequestParam(defaultValue = "false") boolean techo,
            @RequestParam(defaultValue = "false") boolean iluminacion,
            @RequestParam(defaultValue = "false") boolean taquilla,
            @RequestParam(defaultValue = "false") boolean vigilancia,
            @RequestParam(defaultValue = "false") boolean estacionamiento,
            @RequestParam(defaultValue = "false") boolean bicicletero,
            @RequestParam(required = false) String nivelAccesibilidad) {

        return filas(jdbc,
                "SELECT * FROM fn_vab03_buscar_rutas_accesibles(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                texto(estado),
                texto(dificultad),
                texto(modoPermitido),
                soloTrazadoAccesible,
                sinCierresTotales,
                techo,
                iluminacion,
                taquilla,
                vigilancia,
                estacionamiento,
                bicicletero,
                texto(nivelAccesibilidad));
    }

    // =================================================================== REQ-B-03 · RUTAS FIJAS (rol_admin)

    @PostMapping("/fijas")
    @Transactional
    public Map<String, Object> crearRutaFija(@RequestBody SolicitudRutaFija s) {
        String est = requerido(s.nombreEstado(), "nombreEstado");
        String mun = requerido(s.nombreMunicipio(), "nombreMunicipio");
        String nom = requerido(s.nombreRuta(), "nombreRuta");

        jdbc.update("""
                INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad)
                VALUES (?, ?, ?, ?::time, ?)""",
                est, mun, nom,
                requerido(s.mejorHorarioInicio(), "mejorHorarioInicio"),
                requerido(s.nivelDificultad(), "nivelDificultad"));

        jdbc.update("""
                INSERT INTO ruta_fija (NombreEstado, NombreMunicipio, NombreRuta, ExpertoCurador)
                VALUES (?, ?, ?, ?)""",
                est, mun, nom, requerido(s.expertoCurador(), "expertoCurador"));

        insertarCategorias(est, mun, nom, s.categorias());
        insertarEtapasYTramos(est, mun, nom, s.etapas());

        verificarReglasDiferidas(jdbc);
        return ok("Ruta fija «" + nom + "» creada.", "ruta", detalle(est, mun, nom));
    }

    @PutMapping("/fijas")
    @Transactional
    public Map<String, Object> actualizarRutaFija(
            @RequestParam String estado,
            @RequestParam String municipio,
            @RequestParam String ruta,
            @RequestBody SolicitudRutaFija s) {

        String est = requerido(estado, "estado");
        String mun = requerido(municipio, "municipio");
        String nomActual = requerido(ruta, "ruta");
        exigirRutaFija(est, mun, nomActual);

        String nuevoNombre = conTexto(s.nombreRuta()) ? s.nombreRuta().trim() : nomActual;

        jdbc.update("""
                UPDATE ruta
                   SET NombreRuta         = ?,
                       MejorHorarioInicio = ?::time,
                       NivelDificultad    = ?
                 WHERE (NombreEstado, NombreMunicipio, NombreRuta) = (?, ?, ?)""",
                nuevoNombre,
                requerido(s.mejorHorarioInicio(), "mejorHorarioInicio"),
                requerido(s.nivelDificultad(), "nivelDificultad"),
                est, mun, nomActual);

        jdbc.update("""
                UPDATE ruta_fija
                   SET ExpertoCurador = ?
                 WHERE (NombreEstado, NombreMunicipio, NombreRuta) = (?, ?, ?)""",
                requerido(s.expertoCurador(), "expertoCurador"),
                est, mun, nuevoNombre);

        if (s.categorias() != null) {
            jdbc.update("DELETE FROM clasifica_ruta WHERE (EstadoRuta, MunicipioRuta, NombreRuta) = (?, ?, ?)",
                    est, mun, nuevoNombre);
            insertarCategorias(est, mun, nuevoNombre, s.categorias());
        }

        if (s.etapas() != null) {
            reemplazarEtapasInterno(est, mun, nuevoNombre, s.etapas());
        }

        verificarReglasDiferidas(jdbc);
        return ok("Ruta fija «" + nuevoNombre + "» actualizada.", "ruta", detalle(est, mun, nuevoNombre));
    }

    @DeleteMapping("/fijas")
    @Transactional
    public Map<String, Object> eliminarRutaFija(
            @RequestParam String estado,
            @RequestParam String municipio,
            @RequestParam String ruta) {

        String est = requerido(estado, "estado");
        String mun = requerido(municipio, "municipio");
        String nom = requerido(ruta, "ruta");
        exigirRutaFija(est, mun, nom);

        jdbc.update("DELETE FROM ruta WHERE (NombreEstado, NombreMunicipio, NombreRuta) = (?, ?, ?)",
                est, mun, nom);
        verificarReglasDiferidas(jdbc);
        return ok("Ruta fija «" + nom + "» eliminada.");
    }

    // =================================================================== REQ-B-04 · RUTAS DINÁMICAS (rol_visitante)

    @PostMapping("/dinamicas")
    @Transactional
    public Map<String, Object> crearRutaDinamica(@RequestBody SolicitudRutaDinamica s) {
        SesionActual sesion = ContextoSeguridad.exigir();
        Map<String, Object> vis = fila(jdbc,
                "SELECT TipoDocumento, NumeroDocumento FROM visitante WHERE IdUsuario = ?",
                sesion.idUsuario());

        String est = requerido(s.nombreEstado(), "nombreEstado");
        String mun = requerido(s.nombreMunicipio(), "nombreMunicipio");
        String nom = requerido(s.nombreRuta(), "nombreRuta");

        // Orden compatible con RLS (07_seguridad.sql): primero ruta, enseguida ruta_dinamica
        // para que fn_rls_ruta_es_del_visitante_actual autorice preferencias, categorías, etapas y transita.
        jdbc.update("""
                INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad)
                VALUES (?, ?, ?, ?::time, ?)""",
                est, mun, nom,
                requerido(s.mejorHorarioInicio(), "mejorHorarioInicio"),
                requerido(s.nivelDificultad(), "nivelDificultad"));

        jdbc.update("""
                INSERT INTO ruta_dinamica (NombreEstado, NombreMunicipio, NombreRuta, TipoDocumento, NumeroDocumento)
                VALUES (?, ?, ?, ?, ?)""",
                est, mun, nom, vis.get("tipodocumento"), vis.get("numerodocumento"));

        insertarPreferencias(est, mun, nom, s.preferenciasTransporte());
        insertarCategorias(est, mun, nom, s.categorias());
        insertarEtapasYTramos(est, mun, nom, s.etapas());

        verificarReglasDiferidas(jdbc);
        return ok("Ruta dinámica «" + nom + "» creada.", "ruta", detalle(est, mun, nom));
    }

    @PutMapping("/dinamicas")
    @Transactional
    public Map<String, Object> actualizarRutaDinamica(
            @RequestParam String estado,
            @RequestParam String municipio,
            @RequestParam String ruta,
            @RequestBody SolicitudRutaDinamica s) {

        String est = requerido(estado, "estado");
        String mun = requerido(municipio, "municipio");
        String nomActual = requerido(ruta, "ruta");
        exigirRutaDinamicaPropia(est, mun, nomActual);

        String nuevoNombre = conTexto(s.nombreRuta()) ? s.nombreRuta().trim() : nomActual;

        jdbc.update("""
                UPDATE ruta
                   SET NombreRuta         = ?,
                       MejorHorarioInicio = ?::time,
                       NivelDificultad    = ?
                 WHERE (NombreEstado, NombreMunicipio, NombreRuta) = (?, ?, ?)""",
                nuevoNombre,
                requerido(s.mejorHorarioInicio(), "mejorHorarioInicio"),
                requerido(s.nivelDificultad(), "nivelDificultad"),
                est, mun, nomActual);

        if (s.preferenciasTransporte() != null) {
            jdbc.update("""
                    DELETE FROM ruta_dinamica_preferencia
                     WHERE (NombreEstado, NombreMunicipio, NombreRuta) = (?, ?, ?)""",
                    est, mun, nuevoNombre);
            insertarPreferencias(est, mun, nuevoNombre, s.preferenciasTransporte());
        }

        if (s.categorias() != null) {
            jdbc.update("DELETE FROM clasifica_ruta WHERE (EstadoRuta, MunicipioRuta, NombreRuta) = (?, ?, ?)",
                    est, mun, nuevoNombre);
            insertarCategorias(est, mun, nuevoNombre, s.categorias());
        }

        if (s.etapas() != null) {
            reemplazarEtapasInterno(est, mun, nuevoNombre, s.etapas());
        }

        verificarReglasDiferidas(jdbc);
        return ok("Ruta dinámica «" + nuevoNombre + "» actualizada.", "ruta", detalle(est, mun, nuevoNombre));
    }

    @DeleteMapping("/dinamicas")
    @Transactional
    public Map<String, Object> eliminarRutaDinamica(
            @RequestParam String estado,
            @RequestParam String municipio,
            @RequestParam String ruta) {

        String est = requerido(estado, "estado");
        String mun = requerido(municipio, "municipio");
        String nom = requerido(ruta, "ruta");
        exigirRutaDinamicaPropia(est, mun, nom);

        jdbc.update("DELETE FROM ruta WHERE (NombreEstado, NombreMunicipio, NombreRuta) = (?, ?, ?)",
                est, mun, nom);
        verificarReglasDiferidas(jdbc);
        return ok("Ruta dinámica «" + nom + "» eliminada.");
    }

    // =================================================================== REQ-B-05 · REEMPLAZO ATÓMICO DE ETAPAS Y TRANSITA

    @PutMapping("/etapas")
    @Transactional
    public Map<String, Object> reemplazarEtapas(
            @RequestParam String estado,
            @RequestParam String municipio,
            @RequestParam String ruta,
            @RequestBody List<SolicitudEtapa> etapas) {

        String est = requerido(estado, "estado");
        String mun = requerido(municipio, "municipio");
        String nom = requerido(ruta, "ruta");

        SesionActual sesion = ContextoSeguridad.exigir();
        if (sesion.esRol("admin")) {
            exigirRutaFija(est, mun, nom);
        } else if (sesion.esRol("visitante")) {
            exigirRutaDinamicaPropia(est, mun, nom);
        } else {
            throw ErrorSeguridad.prohibido("No tienes permiso para modificar etapas de rutas.");
        }

        reemplazarEtapasInterno(est, mun, nom, etapas);
        verificarReglasDiferidas(jdbc);
        return ok("Etapas de la ruta «" + nom + "» actualizadas.", "ruta", detalle(est, mun, nom));
    }

    // =================================================================== Auxiliares privados

    private List<Map<String, Object>> consultarEtapasConTramos(String estado, String municipio, String ruta) {
        List<Map<String, Object>> etapas = filas(jdbc, """
                SELECT e.NumeroOrden,
                       e.TiempoTraslado,
                       e.TiempoPermanencia,
                       CASE WHEN e.NombreHito IS NOT NULL THEN 'hito' ELSE 'parada' END AS TipoPunto,
                       COALESCE(e.NombreHito, p.Nombre) AS NombrePunto,
                       e.EstadoHito,
                       e.MunicipioHito,
                       e.ParroquiaHito,
                       e.NombreHito,
                       h.EstadoOperativo AS EstadoOperativoHito,
                       e.CodigoParada,
                       p.Nombre          AS NombreParada,
                       p.Modalidad       AS ModalidadParada,
                       p.TarifaBasica    AS TarifaParada,
                       p.EstadoOperativo AS EstadoOperativoParada,
                       COALESCE(h.Latitud, p.Latitud)   AS Latitud,
                       COALESCE(h.Longitud, p.Longitud) AS Longitud,
                       COALESCE(h.Elevacion, p.Elevacion) AS Elevacion
                  FROM etapa e
                  LEFT JOIN hito h
                    ON (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito)
                     = (e.EstadoHito, e.MunicipioHito, e.ParroquiaHito, e.NombreHito)
                  LEFT JOIN parada p ON p.CodigoParada = e.CodigoParada
                 WHERE (e.NombreEstado, e.NombreMunicipio, e.NombreRuta) = (?, ?, ?)
                 ORDER BY e.NumeroOrden""", estado, municipio, ruta);

        List<Map<String, Object>> tramosRuta = filas(jdbc, """
                SELECT tr.NumeroOrden,
                       tr.Secuencia,
                       t.CodigoVia,
                       t.NombreVia,
                       t.TipoVia,
                       t.NumeroTramo,
                       t.Longitud,
                       t.Desnivel,
                       t.Trazado,
                       t.EstadoOperativo,
                       t.CodigoNodoInicio,
                       t.CodigoNodoFin,
                       t.ModosPermitidos
                  FROM transita tr
                  JOIN v_tramo_con_desnivel t ON (t.CodigoVia, t.NumeroTramo) = (tr.CodigoVia, tr.NumeroTramo)
                 WHERE (tr.NombreEstado, tr.NombreMunicipio, tr.NombreRuta) = (?, ?, ?)
                 ORDER BY tr.NumeroOrden, tr.Secuencia""", estado, municipio, ruta);

        Map<Integer, List<Map<String, Object>>> porOrden = new LinkedHashMap<>();
        for (Map<String, Object> tr : tramosRuta) {
            Integer orden = ((Number) tr.get("numeroorden")).intValue();
            porOrden.computeIfAbsent(orden, k -> new ArrayList<>()).add(tr);
        }

        List<Map<String, Object>> salida = new ArrayList<>(etapas.size());
        for (Map<String, Object> e : etapas) {
            Map<String, Object> copia = new LinkedHashMap<>(e);
            Integer orden = ((Number) e.get("numeroorden")).intValue();
            copia.put("tramos", porOrden.getOrDefault(orden, List.of()));
            salida.add(copia);
        }
        return salida;
    }

    private void exigirRutaFija(String estado, String municipio, String ruta) {
        Integer n = jdbc.queryForObject("""
                SELECT COUNT(*) FROM ruta_fija
                 WHERE (NombreEstado, NombreMunicipio, NombreRuta) = (?, ?, ?)""",
                Integer.class, estado, municipio, ruta);
        if (n == null || n == 0) {
            throw new IllegalArgumentException("No existe la ruta fija «" + ruta + "» en " + municipio + ", " + estado + ".");
        }
    }

    private void exigirRutaDinamicaPropia(String estado, String municipio, String ruta) {
        // RLS pol_rdin_visitante solo expone al visitante sus propias filas en ruta_dinamica.
        Integer n = jdbc.queryForObject("""
                SELECT COUNT(*) FROM ruta_dinamica
                 WHERE (NombreEstado, NombreMunicipio, NombreRuta) = (?, ?, ?)""",
                Integer.class, estado, municipio, ruta);
        if (n == null || n == 0) {
            throw new IllegalArgumentException(
                    "No existe una ruta dinámica propia con el nombre «" + ruta + "» en " + municipio + ", " + estado + ".");
        }
    }

    private void insertarCategorias(String estado, String municipio, String ruta, List<String> categorias) {
        for (String cat : listaLimpia(categorias)) {
            jdbc.update("""
                    INSERT INTO clasifica_ruta (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria)
                    VALUES (?, ?, ?, ?)""", estado, municipio, ruta, cat);
        }
    }

    private void insertarPreferencias(String estado, String municipio, String ruta, List<String> preferencias) {
        for (String pref : listaLimpia(preferencias)) {
            jdbc.update("""
                    INSERT INTO ruta_dinamica_preferencia (NombreEstado, NombreMunicipio, NombreRuta, PreferenciaTransporte)
                    VALUES (?, ?, ?, ?)""", estado, municipio, ruta, pref);
        }
    }

    private void reemplazarEtapasInterno(String estado, String municipio, String ruta, List<SolicitudEtapa> etapas) {
        jdbc.update("DELETE FROM etapa WHERE (NombreEstado, NombreMunicipio, NombreRuta) = (?, ?, ?)",
                estado, municipio, ruta);
        insertarEtapasYTramos(estado, municipio, ruta, etapas);
        validarHitosDeExperiencias(estado, municipio, ruta);
    }

    private void insertarEtapasYTramos(String estado, String municipio, String ruta, List<SolicitudEtapa> etapas) {
        if (etapas == null) return;
        int ordenAuto = 1;
        for (SolicitudEtapa e : etapas) {
            if (e == null) continue;
            int orden = e.numeroOrden() != null ? e.numeroOrden() : ordenAuto;
            int traslado = e.tiempoTraslado() != null ? e.tiempoTraslado() : (orden == 1 ? 0 : 0);
            int permanencia = e.tiempoPermanencia() != null ? e.tiempoPermanencia() : 0;

            String estHito = e.hito() != null ? texto(e.hito().estado()) : texto(e.estadoHito());
            String munHito = e.hito() != null ? texto(e.hito().municipio()) : texto(e.municipioHito());
            String parHito = e.hito() != null ? texto(e.hito().parroquia()) : texto(e.parroquiaHito());
            String nomHito = e.hito() != null ? texto(e.hito().nombre()) : texto(e.nombreHito());
            String codParada = texto(e.codigoParada());
            if (codParada != null) {
                codParada = codParada.toUpperCase();
            }

            jdbc.update("""
                    INSERT INTO etapa (
                        NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden,
                        TiempoTraslado, TiempoPermanencia,
                        EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
                    estado, municipio, ruta, orden,
                    traslado, permanencia,
                    estHito, munHito, parHito, nomHito, codParada);

            if (e.tramos() != null) {
                int secAuto = 1;
                for (TramoTransitado tr : e.tramos()) {
                    if (tr == null) continue;
                    int secuencia = tr.secuencia() != null ? tr.secuencia() : secAuto;
                    jdbc.update("""
                            INSERT INTO transita (
                                NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden,
                                CodigoVia, NumeroTramo, Secuencia
                            ) VALUES (?, ?, ?, ?, ?, ?, ?)""",
                            estado, municipio, ruta, orden,
                            requerido(tr.codigoVia(), "codigoVia").toUpperCase(),
                            tr.numeroTramo(),
                            secuencia);
                    secAuto = Math.max(secAuto + 1, secuencia + 1);
                }
            }

            ordenAuto = Math.max(ordenAuto + 1, orden + 1);
        }
    }

    /**
     * Protege la invariante inter-módulo RR-C-06 al editar las etapas de una ruta:
     * todo hito incluido en una experiencia asociada a la ruta debe seguir presente en sus etapas.
     */
    private void validarHitosDeExperiencias(String estado, String municipio, String ruta) {
        List<Map<String, Object>> huerfanos = filas(jdbc, """
                SELECT i.NombreHito, x.Titulo
                  FROM experiencia x
                  JOIN incluye_hito i ON (i.Titulo, i.FechaActivacion) = (x.Titulo, x.FechaActivacion)
                 WHERE (x.EstadoRuta, x.MunicipioRuta, x.NombreRuta) = (?, ?, ?)
                   AND NOT EXISTS (
                       SELECT 1 FROM etapa e
                        WHERE (e.NombreEstado, e.NombreMunicipio, e.NombreRuta)
                            = (x.EstadoRuta, x.MunicipioRuta, x.NombreRuta)
                          AND (e.EstadoHito, e.MunicipioHito, e.ParroquiaHito, e.NombreHito)
                            = (i.EstadoHito, i.MunicipioHito, i.ParroquiaHito, i.NombreHito)
                   )
                 LIMIT 1""", estado, municipio, ruta);
        if (!huerfanos.isEmpty()) {
            Map<String, Object> h = huerfanos.get(0);
            throw new IllegalArgumentException(
                    "RR-C-06: no se puede retirar el hito «" + h.get("nombrehito")
                            + "» de la ruta porque forma parte de la experiencia «" + h.get("titulo") + "».");
        }
    }
}
