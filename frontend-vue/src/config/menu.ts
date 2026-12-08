// Menú lateral por rol, tal como en los prototipos M-01 a M-21 · Autoría: Nadibeth Buiz
// Roles admin y auditor + Bitácora de auditoría: Aaron Rojas
// Las opciones de los módulos A (Stephany Trias) y B (Aaron Rojas) apuntan a «en construcción»
// hasta que sus autores entreguen sus pantallas; basta con cambiar su «ruta» aquí.
import type { TipoActor } from '@/stores/sesion'

export interface OpcionMenu {
  titulo: string
  ruta: string
  icono: string
  modulo: 'A' | 'B' | 'C' | 'Seguridad' | 'General'
  autor?: string
}

const A = (titulo: string, clave: string, icono: string): OpcionMenu => ({ titulo, ruta: `/pendiente/${clave}`, icono, modulo: 'A', autor: 'Stephany Trias' })
const B_OK = (titulo: string, ruta: string, icono: string): OpcionMenu => ({ titulo, ruta, icono, modulo: 'B', autor: 'Aaron Rojas' })
const C = (titulo: string, ruta: string, icono: string): OpcionMenu => ({ titulo, ruta, icono, modulo: 'C', autor: 'Nadibeth Buiz' })
const SEG = (titulo: string, ruta: string, icono: string): OpcionMenu => ({ titulo, ruta, icono, modulo: 'Seguridad', autor: 'Aaron Rojas' })
const INICIO: OpcionMenu = { titulo: 'Inicio', ruta: '/', icono: 'inicio', modulo: 'General' }
const REPORTES: OpcionMenu = { titulo: 'Reportes', ruta: '/reportes', icono: 'reportes', modulo: 'General' }

export const MENU: Record<TipoActor, OpcionMenu[]> = {
  visitante: [
    A('Explorar', 'a-explorar', 'explorar'),
    B_OK('Buscar rutas', '/b/rutas', 'buscar'),
    A('Agenda cultural', 'a-agenda', 'agenda'),
    A('Mis recorridos', 'a-recorridos', 'recorrido'),
    A('Mis visitas', 'a-visitas', 'visita'),
    C('Credenciales', '/c/credenciales', 'credencial'),
    C('Guías', '/c/guias', 'guias'),
    C('Experiencias', '/c/experiencias', 'experiencia'),
    B_OK('Incidencias', '/b/incidencias', 'incidencia'),
    B_OK('Notificaciones', '/b/notificaciones', 'campana'),
    A('Valoraciones', 'a-valoraciones', 'estrella'),
    REPORTES,
    C('Mi perfil', '/c/perfil', 'perfil'),
  ],
  comercio: [
    INICIO,
    C('Servicios', '/c/servicios', 'servicios'),
    C('Experiencias', '/c/experiencias', 'experiencia'),
    C('Validar credenciales', '/c/validador', 'validar'),
    B_OK('Notificaciones', '/b/notificaciones', 'campana'),
    REPORTES,
    C('Perfil del comercio', '/c/mi-ficha', 'tienda'),
  ],
  guia: [
    INICIO,
    B_OK('Rutas y consultas', '/b/rutas', 'ruta'),
    C('Servicios', '/c/servicios', 'servicios'),
    C('Experiencias', '/c/experiencias', 'experiencia'),
    C('Validar credenciales', '/c/validador', 'validar'),
    B_OK('Incidencias', '/b/incidencias', 'incidencia'),
    B_OK('Notificaciones', '/b/notificaciones', 'campana'),
    REPORTES,
    C('Mi ficha de guía', '/c/mi-ficha', 'certificado'),
  ],
  institucion: [
    INICIO,
    A('Hitos', 'a-hitos', 'hito'),
    A('Eventos', 'a-eventos', 'eventos'),
    B_OK('Rutas y consultas', '/b/rutas', 'ruta'),
    C('Funcionarios', '/c/funcionarios', 'funcionarios'),
    C('Servicios', '/c/servicios', 'servicios'),
    B_OK('Incidencias', '/b/incidencias', 'incidencia'),
    B_OK('Notificaciones', '/b/notificaciones', 'campana'),
    REPORTES,
    C('Perfil institucional', '/c/mi-ficha', 'institucion'),
  ],
  funcionario: [
    C('Bandeja', '/c/bandeja', 'bandeja'),
    B_OK('Incidencias', '/b/incidencias', 'incidencia'),
    B_OK('Red vial y paradas', '/b/red-vial', 'tramo'),
    B_OK('Notificaciones', '/b/notificaciones', 'campana'),
    C('Historial', '/c/bandeja?ver=historial', 'historial'),
    REPORTES,
    C('Mi perfil', '/c/mi-ficha', 'perfil'),
  ],
  admin: [
    SEG('Bitácora de auditoría', '/auditoria/bitacora', 'escudo'),
    A('Hitos y territorio', 'a-hitos', 'hito'),
    A('Eventos', 'a-eventos', 'eventos'),
    B_OK('Red vial y paradas', '/b/red-vial', 'tramo'),
    B_OK('Rutas fijas', '/b/rutas', 'ruta'),
    B_OK('Incidencias', '/b/incidencias', 'incidencia'),
    B_OK('Notificaciones', '/b/notificaciones', 'campana'),
    C('Vistas del módulo C', '/c/vistas', 'vista'),
    REPORTES,
  ],
  auditor: [
    SEG('Bitácora de auditoría', '/auditoria/bitacora', 'escudo'),
  ],
}

/** Texto de la pastilla de rol bajo el logo («• Oferente · Comercio»). */
export const PASTILLA_ROL: Record<TipoActor, string> = {
  visitante: 'Visitante',
  comercio: 'Oferente · Comercio',
  guia: 'Oferente · Guía',
  institucion: 'Institución',
  funcionario: 'Funcionario',
  admin: 'Administrador',
  auditor: 'Auditor · Solo lectura',
}

export const PENDIENTES: Record<string, { titulo: string; modulo: string; autor: string }> = {
  'a-explorar': { titulo: 'Explorar hitos y ficha integral (CON-01)', modulo: 'A', autor: 'Stephany Trias' },
  'a-agenda': { titulo: 'Agenda cultural (VA-A-03)', modulo: 'A', autor: 'Stephany Trias' },
  'a-recorridos': { titulo: 'Mis recorridos (REQ-A-08)', modulo: 'A', autor: 'Stephany Trias' },
  'a-visitas': { titulo: 'Mis visitas (REQ-A-09)', modulo: 'A', autor: 'Stephany Trias' },
  'a-valoraciones': { titulo: 'Valoraciones de hitos y rutas (REQ-A-10)', modulo: 'A', autor: 'Stephany Trias' },
  'a-hitos': { titulo: 'Hitos y ficha integral (CON-01)', modulo: 'A', autor: 'Stephany Trias' },
  'a-eventos': { titulo: 'Eventos culturales (REQ-A-06)', modulo: 'A', autor: 'Stephany Trias' },
}

export function menuDe(rol: TipoActor): OpcionMenu[] {
  return MENU[rol] ?? []
}
