// Menú por rol · Autoría: Nadibeth Buiz
// Cada opción declara qué roles la ven. Las pantallas de los módulos A y B quedan
// enlazadas a «en construcción» hasta que sus autores las completen.
import type { TipoActor } from '@/stores/sesion'
import { REPORTES } from './reportes'

export interface OpcionMenu {
  titulo: string
  ruta: string
  roles: TipoActor[]
  grupo: string
  modulo: 'A' | 'B' | 'C' | 'General'
  autor?: string
}

const TODOS: TipoActor[] = ['visitante', 'guia', 'comercio', 'institucion', 'funcionario']

export const MENU: OpcionMenu[] = [
  { titulo: 'Inicio', ruta: '/', roles: TODOS, grupo: 'General', modulo: 'General' },

  // ----- Módulo C · Nadibeth Buiz
  { titulo: 'Mis credenciales', ruta: '/c/mis-credenciales', roles: ['visitante'], grupo: 'Boletería', modulo: 'C', autor: 'Nadibeth Buiz' },
  { titulo: 'Validar y canjear credenciales', ruta: '/c/validador', roles: ['comercio', 'guia'], grupo: 'Boletería', modulo: 'C', autor: 'Nadibeth Buiz' },
  { titulo: 'Experiencias promocionales', ruta: '/c/experiencias', roles: ['visitante', 'guia', 'comercio', 'institucion'], grupo: 'Boletería', modulo: 'C', autor: 'Nadibeth Buiz' },
  { titulo: 'Buscar guías', ruta: '/c/guias', roles: ['visitante'], grupo: 'Actores', modulo: 'C', autor: 'Nadibeth Buiz' },
  { titulo: 'Mis servicios', ruta: '/c/mis-servicios', roles: ['comercio', 'guia', 'institucion'], grupo: 'Actores', modulo: 'C', autor: 'Nadibeth Buiz' },
  { titulo: 'Funcionarios y enlace', ruta: '/c/funcionarios', roles: ['institucion'], grupo: 'Actores', modulo: 'C', autor: 'Nadibeth Buiz' },
  { titulo: 'Bandeja del funcionario', ruta: '/c/bandeja', roles: ['funcionario'], grupo: 'Actores', modulo: 'C', autor: 'Nadibeth Buiz' },
  { titulo: 'Vistas del módulo C', ruta: '/c/vistas', roles: ['institucion', 'funcionario'], grupo: 'Actores', modulo: 'C', autor: 'Nadibeth Buiz' },

  // ----- Módulo A · Stephany Trias (pendiente)
  { titulo: 'Hitos y ficha integral', ruta: '/pendiente/a-hitos', roles: TODOS, grupo: 'Territorio e hitos', modulo: 'A', autor: 'Stephany Trias' },
  { titulo: 'Mis recorridos y visitas', ruta: '/pendiente/a-recorridos', roles: ['visitante'], grupo: 'Territorio e hitos', modulo: 'A', autor: 'Stephany Trias' },
  { titulo: 'Agenda cultural', ruta: '/pendiente/a-agenda', roles: ['visitante', 'guia', 'institucion'], grupo: 'Territorio e hitos', modulo: 'A', autor: 'Stephany Trias' },

  // ----- Módulo B · Aaron Rojas (pendiente)
  { titulo: 'Rutas', ruta: '/pendiente/b-rutas', roles: TODOS, grupo: 'Rutas y red vial', modulo: 'B', autor: 'Aaron Rojas' },
  { titulo: 'Incidencias', ruta: '/pendiente/b-incidencias', roles: ['visitante', 'guia', 'funcionario'], grupo: 'Rutas y red vial', modulo: 'B', autor: 'Aaron Rojas' },
  { titulo: 'Notificaciones', ruta: '/pendiente/b-notificaciones', roles: TODOS, grupo: 'Rutas y red vial', modulo: 'B', autor: 'Aaron Rojas' },

  // ----- Reportes (todos los módulos)
  ...REPORTES.map((r): OpcionMenu => ({
    titulo: `${r.codigo.toUpperCase()} · ${r.titulo}`,
    ruta: `/reportes/${r.codigo}`,
    roles: r.roles,
    grupo: 'Reportes',
    modulo: r.modulo,
    autor: r.autor,
  })),
]

export const PENDIENTES: Record<string, { titulo: string; modulo: string; autor: string }> = {
  'a-hitos': { titulo: 'Hitos y ficha integral (CON-01)', modulo: 'A', autor: 'Stephany Trias' },
  'a-recorridos': { titulo: 'Mis recorridos y visitas (REQ-A-08, REQ-A-09)', modulo: 'A', autor: 'Stephany Trias' },
  'a-agenda': { titulo: 'Agenda cultural (VA-A-03)', modulo: 'A', autor: 'Stephany Trias' },
  'b-rutas': { titulo: 'Rutas (CON-02, CON-03, CON-06)', modulo: 'B', autor: 'Aaron Rojas' },
  'b-incidencias': { titulo: 'Incidencias (REQ-B-06 a REQ-B-08)', modulo: 'B', autor: 'Aaron Rojas' },
  'b-notificaciones': { titulo: 'Centro de notificaciones (VA-B-01)', modulo: 'B', autor: 'Aaron Rojas' },
}

export function menuDe(rol: TipoActor): OpcionMenu[] {
  return MENU.filter((o) => o.roles.includes(rol))
}
