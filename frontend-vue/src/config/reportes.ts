// Catálogo de reportes · Autoría de la sección C: Nadibeth Buiz
// Cada reporte declara su pregunta del negocio, los roles que lo ven y sus columnas
// (las claves van en minúscula porque así devuelve PostgreSQL los nombres de columna).
import type { TipoActor } from '@/stores/sesion'

export interface Columna {
  clave: string
  titulo: string
  tipo?: 'numero' | 'dinero' | 'porcentaje' | 'fecha' | 'fechahora' | 'logico'
}

export interface Reporte {
  codigo: string
  titulo: string
  pregunta: string
  roles: TipoActor[]
  modulo: 'A' | 'B' | 'C'
  autor: string
  columnas: Columna[]
  /** Si el rol es uno de estos, solo ve sus propias filas (la columna guarda su IdUsuario). */
  soloPropias?: { roles: TipoActor[]; columna: string }
  disponible: boolean
}

export const REPORTES: Reporte[] = [
  {
    codigo: 'rep-c-01', modulo: 'C', autor: 'Nadibeth Buiz', disponible: true,
    titulo: 'Afluencia y recaudación por hito',
    pregunta: '¿Cuántas credenciales y beneficiarios recibió cada hito por mes, cuánto se recaudó y qué porcentaje se canjeó?',
    roles: ['admin', 'institucion', 'funcionario'],
    columnas: [
      { clave: 'estado', titulo: 'Estado' }, { clave: 'municipio', titulo: 'Municipio' },
      { clave: 'parroquia', titulo: 'Parroquia' }, { clave: 'hito', titulo: 'Hito' }, { clave: 'mes', titulo: 'Mes' },
      { clave: 'credencialesemitidas', titulo: 'Emitidas', tipo: 'numero' },
      { clave: 'canjeadas', titulo: 'Canjeadas', tipo: 'numero' },
      { clave: 'canceladas', titulo: 'Canceladas', tipo: 'numero' },
      { clave: 'vencidas', titulo: 'Vencidas', tipo: 'numero' },
      { clave: 'pendientes', titulo: 'Pendientes', tipo: 'numero' },
      { clave: 'beneficiariosatendidos', titulo: 'Beneficiarios', tipo: 'numero' },
      { clave: 'montorecaudado', titulo: 'Recaudado', tipo: 'dinero' },
      { clave: 'porcentajecanje', titulo: '% canje', tipo: 'porcentaje' },
    ],
  },
  {
    codigo: 'rep-c-02', modulo: 'C', autor: 'Nadibeth Buiz', disponible: true,
    titulo: 'Demanda de servicios en ruta',
    pregunta: '¿Qué tipologías de servicio se reservan más, de qué oferentes y con qué ingresos?',
    roles: ['admin', 'institucion', 'comercio', 'guia'],
    soloPropias: { roles: ['comercio', 'guia'], columna: 'idusuariooferente' },
    columnas: [
      { clave: 'periodo', titulo: 'Período' }, { clave: 'tipologia', titulo: 'Tipología' },
      { clave: 'tipooferente', titulo: 'Tipo de oferente' }, { clave: 'identificadoroferente', titulo: 'RIF / RTN' },
      { clave: 'oferente', titulo: 'Oferente' }, { clave: 'servicio', titulo: 'Servicio' },
      { clave: 'reservas', titulo: 'Reservas', tipo: 'numero' },
      { clave: 'beneficiarios', titulo: 'Beneficiarios', tipo: 'numero' },
      { clave: 'montoabonado', titulo: 'Monto', tipo: 'dinero' },
    ],
  },
  {
    codigo: 'rep-c-03', modulo: 'C', autor: 'Nadibeth Buiz', disponible: true,
    titulo: 'Desempeño de guías',
    pregunta: '¿Qué guías dirigen más experiencias, en qué rutas están adscritos y cómo califican los visitantes esas rutas?',
    roles: ['admin', 'visitante', 'institucion', 'guia'],
    columnas: [
      { clave: 'nombres', titulo: 'Nombres' }, { clave: 'apellidos', titulo: 'Apellidos' },
      { clave: 'numerortn', titulo: 'RTN' }, { clave: 'idiomas', titulo: 'Idiomas' },
      { clave: 'especialidades', titulo: 'Especialidades' }, { clave: 'zona', titulo: 'Zona' },
      { clave: 'rutasadscritas', titulo: 'Rutas adscritas' },
      { clave: 'experienciastotales', titulo: 'Experiencias', tipo: 'numero' },
      { clave: 'experienciasvigentes', titulo: 'Vigentes', tipo: 'numero' },
      { clave: 'evaluaciones', titulo: 'Evaluaciones', tipo: 'numero' },
      { clave: 'calificacionpromedio', titulo: 'Calificación', tipo: 'numero' },
      { clave: 'seguridadpromedio', titulo: 'Seguridad', tipo: 'numero' },
    ],
  },
  {
    codigo: 'rep-c-04', modulo: 'C', autor: 'Nadibeth Buiz', disponible: true,
    titulo: 'Perfil de visitantes y accesibilidad',
    pregunta: '¿De qué países vienen los visitantes, qué idiomas hablan y qué necesidades de accesibilidad declaran?',
    roles: ['admin', 'institucion'],
    columnas: [
      { clave: 'paisorigen', titulo: 'País de origen' }, { clave: 'idiomanativo', titulo: 'Idioma nativo' },
      { clave: 'visitantes', titulo: 'Visitantes', tipo: 'numero' },
      { clave: 'conaccesibilidad', titulo: 'Con accesibilidad', tipo: 'numero' },
      { clave: 'necesidadesdeclaradas', titulo: 'Necesidades declaradas' },
    ],
  },
  {
    codigo: 'rep-c-05', modulo: 'C', autor: 'Nadibeth Buiz', disponible: true,
    titulo: 'Control de validaciones',
    pregunta: '¿Cuántas credenciales asignadas a un validador se canjearon, siguen pendientes o vencieron sin uso en un período?',
    roles: ['admin', 'comercio', 'guia', 'institucion'],
    soloPropias: { roles: ['comercio', 'guia'], columna: 'idusuariovalidador' },
    columnas: [
      { clave: 'validador', titulo: 'Validador' }, { clave: 'tipovalidador', titulo: 'Tipo' },
      { clave: 'fecha', titulo: 'Fecha', tipo: 'fecha' },
      { clave: 'asignadas', titulo: 'Asignadas', tipo: 'numero' },
      { clave: 'canjeadas', titulo: 'Canjeadas', tipo: 'numero' },
      { clave: 'pendientes', titulo: 'Pendientes', tipo: 'numero' },
      { clave: 'vencidas', titulo: 'Vencidas', tipo: 'numero' },
      { clave: 'canceladas', titulo: 'Canceladas', tipo: 'numero' },
      { clave: 'beneficiariosatendidos', titulo: 'Beneficiarios', tipo: 'numero' },
      { clave: 'horapico', titulo: 'Hora pico' },
    ],
  },
  // Módulo A (Stephany Trias) y módulo B (Aaron Rojas): cada autor completa los suyos.
  ...[
    ['rep-a-01', 'Estado de conservación de hitos por territorio'],
    ['rep-a-02', 'Hitos y rutas mejor y peor evaluados'],
    ['rep-a-03', 'Afluencia de visitas por hito'],
    ['rep-a-04', 'Eventos culturales por región y mes'],
    ['rep-a-05', 'Recorridos completados y abandonados por ruta'],
  ].map(([codigo, titulo]): Reporte => ({
    codigo: codigo!, titulo: titulo!, pregunta: '', modulo: 'A', autor: 'Stephany Trias',
    roles: ['admin', 'institucion', 'guia'], columnas: [], disponible: false,
  })),
  ...[
    ['rep-b-01', 'Monitoreo de incidencias y tiempos de resolución'],
    ['rep-b-02', 'Tramos con mayor frecuencia de cierre'],
    ['rep-b-03', 'Estado operacional de paradas y transbordos'],
    ['rep-b-04', 'Demanda y uso de rutas por categoría'],
  ].map(([codigo, titulo]): Reporte => ({
    codigo: codigo!, titulo: titulo!, pregunta: '', modulo: 'B', autor: 'Aaron Rojas',
    roles: ['admin', 'institucion', 'funcionario', 'guia'], columnas: [], disponible: false,
  })),
]

export function buscarReporte(codigo: string): Reporte | undefined {
  return REPORTES.find((r) => r.codigo === codigo)
}
