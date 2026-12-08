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
   // Módulo A (Stephany Trias) · REP-A-01 a REP-A-05
  {
    codigo: 'rep-a-01', modulo: 'A', autor: 'Stephany Trias', disponible: true,
    titulo: 'Estado de conservación de hitos por territorio',
    pregunta: '¿Cuántos hitos hay por estado, municipio, parroquia y categoría, y cuál es su porcentaje operativo disponible?',
    roles: ['admin', 'institucion', 'guia'],
    columnas: [
      { clave: 'estado', titulo: 'Estado' },
      { clave: 'municipio', titulo: 'Municipio' },
      { clave: 'parroquia', titulo: 'Parroquia' },
      { clave: 'categoria', titulo: 'Categoría' },
      { clave: 'totalhitos', titulo: 'Total hitos', tipo: 'numero' },
      { clave: 'disponibles', titulo: 'Disponibles', tipo: 'numero' },
      { clave: 'enrestauracion', titulo: 'En restauración', tipo: 'numero' },
      { clave: 'clausuradostemporalmente', titulo: 'Clausurados temp.', tipo: 'numero' },
      { clave: 'cerradospermanentemente', titulo: 'Cerrados perm.', tipo: 'numero' },
      { clave: 'porcentajeoperativo', titulo: '% operativo', tipo: 'porcentaje' },
    ],
  },
  {
    codigo: 'rep-a-02', modulo: 'A', autor: 'Stephany Trias', disponible: true,
    titulo: 'Hitos y rutas mejor y peor evaluados',
    pregunta: '¿Qué hitos y rutas tienen las mejores y peores calificaciones promedio e índices de seguridad?',
    roles: ['admin', 'institucion', 'guia', 'visitante'],
    columnas: [
      { clave: 'tipoelemento', titulo: 'Tipo' },
      { clave: 'estado', titulo: 'Estado' },
      { clave: 'municipio', titulo: 'Municipio' },
      { clave: 'parroquia', titulo: 'Parroquia' },
      { clave: 'nombreelemento', titulo: 'Elemento' },
      { clave: 'totalevaluaciones', titulo: 'Evaluaciones', tipo: 'numero' },
      { clave: 'calificacionpromedio', titulo: 'Calificación prom.', tipo: 'numero' },
      { clave: 'seguridadpromedio', titulo: 'Seguridad prom.', tipo: 'numero' },
      { clave: 'calificacionminima', titulo: 'Mín.', tipo: 'numero' },
      { clave: 'calificacionmaxima', titulo: 'Máx.', tipo: 'numero' },
    ],
  },
  {
    codigo: 'rep-a-03', modulo: 'A', autor: 'Stephany Trias', disponible: true,
    titulo: 'Afluencia de visitas por hito',
    pregunta: '¿Cuántas visitas y visitantes únicos recibe cada hito por mes y cuál es su estado operativo?',
    roles: ['admin', 'institucion', 'guia'],
    columnas: [
      { clave: 'estado', titulo: 'Estado' },
      { clave: 'municipio', titulo: 'Municipio' },
      { clave: 'parroquia', titulo: 'Parroquia' },
      { clave: 'hito', titulo: 'Hito' },
      { clave: 'estadooperativo', titulo: 'Estado operativo' },
      { clave: 'mes', titulo: 'Mes' },
      { clave: 'totalvisitas', titulo: 'Total visitas', tipo: 'numero' },
      { clave: 'visitantesunicos', titulo: 'Visitantes únicos', tipo: 'numero' },
    ],
  },
  {
    codigo: 'rep-a-04', modulo: 'A', autor: 'Stephany Trias', disponible: true,
    titulo: 'Eventos culturales por región y mes',
    pregunta: '¿Cuántos eventos culturales se celebran por estado y municipio cada mes y cuántos hitos sede involucran?',
    roles: ['admin', 'institucion', 'guia', 'visitante'],
    columnas: [
      { clave: 'estado', titulo: 'Estado' },
      { clave: 'municipio', titulo: 'Municipio' },
      { clave: 'mes', titulo: 'Mes' },
      { clave: 'totaleventos', titulo: 'Total eventos', tipo: 'numero' },
      { clave: 'hitossedeinvolucrados', titulo: 'Hitos sede', tipo: 'numero' },
      { clave: 'listadoeventos', titulo: 'Eventos programados' },
    ],
  },
  {
    codigo: 'rep-a-05', modulo: 'A', autor: 'Stephany Trias', disponible: true,
    titulo: 'Recorridos completados y abandonados por ruta',
    pregunta: '¿Qué rutas tienen mayor tasa de finalización o abandono y cuál es su duración real promedio?',
    roles: ['admin', 'institucion', 'guia'],
    columnas: [
      { clave: 'estado', titulo: 'Estado' },
      { clave: 'municipio', titulo: 'Municipio' },
      { clave: 'nombreruta', titulo: 'Ruta' },
      { clave: 'niveldificultad', titulo: 'Dificultad' },
      { clave: 'totalrecorridos', titulo: 'Total', tipo: 'numero' },
      { clave: 'completados', titulo: 'Completados', tipo: 'numero' },
      { clave: 'abandonados', titulo: 'Abandonados', tipo: 'numero' },
      { clave: 'encurso', titulo: 'En curso', tipo: 'numero' },
      { clave: 'porcentajecompletados', titulo: '% completados', tipo: 'porcentaje' },
      { clave: 'porcentajeabandonados', titulo: '% abandonados', tipo: 'porcentaje' },
      { clave: 'duracionrealpromediomin', titulo: 'Duración prom. (min)', tipo: 'numero' },
    ],
  },
  // Módulo B (Aaron Rojas) · REP-B-01 a REP-B-04 (M-47 a M-50)
  {
    codigo: 'rep-b-01', modulo: 'B', autor: 'Aaron Rojas', disponible: true,
    titulo: 'Monitoreo de incidencias y tiempos de resolución',
    pregunta: '¿Cuántas incidencias se registran por región y período, cuántas prórrogas acumulan y cuál es el tiempo promedio de resolución?',
    roles: ['admin', 'institucion', 'funcionario', 'guia'],
    columnas: [
      { clave: 'estado', titulo: 'Estado' },
      { clave: 'municipio', titulo: 'Municipio' },
      { clave: 'parroquia', titulo: 'Parroquia' },
      { clave: 'periodo', titulo: 'Período' },
      { clave: 'tipoobjeto', titulo: 'Objeto' },
      { clave: 'estatus', titulo: 'Estatus' },
      { clave: 'totalincidencias', titulo: 'Incidencias', tipo: 'numero' },
      { clave: 'criticas', titulo: 'Críticas', tipo: 'numero' },
      { clave: 'medias', titulo: 'Medias', tipo: 'numero' },
      { clave: 'bajas', titulo: 'Bajas', tipo: 'numero' },
      { clave: 'totalprorrogas', titulo: 'Prórrogas', tipo: 'numero' },
      { clave: 'incidenciasconprorroga', titulo: 'Con prórroga', tipo: 'numero' },
      { clave: 'tiempopromediovalidacionacierrehoras', titulo: 'Prom. val. → cierre (h)', tipo: 'numero' },
      { clave: 'tiempopromediodeteccionacierrehoras', titulo: 'Prom. det. → cierre (h)', tipo: 'numero' },
    ],
  },
  {
    codigo: 'rep-b-02', modulo: 'B', autor: 'Aaron Rojas', disponible: true,
    titulo: 'Tramos con mayor frecuencia de cierre',
    pregunta: '¿Qué tramos viales acumulan más incidencias históricas y mayor duración acumulada de cierres, y qué rutas resultan afectadas?',
    roles: ['admin', 'institucion', 'funcionario', 'guia'],
    columnas: [
      { clave: 'codigovia', titulo: 'Código vía' },
      { clave: 'nombrevia', titulo: 'Vía' },
      { clave: 'numerotramo', titulo: 'Tramo', tipo: 'numero' },
      { clave: 'trazado', titulo: 'Trazado' },
      { clave: 'condicionterreno', titulo: 'Terreno' },
      { clave: 'estadooperativo', titulo: 'Estado operativo' },
      { clave: 'modospermitidos', titulo: 'Modos permitidos' },
      { clave: 'incidenciashistoricas', titulo: 'Inc. históricas', tipo: 'numero' },
      { clave: 'incidenciasactivas', titulo: 'Activas', tipo: 'numero' },
      { clave: 'incidenciascriticas', titulo: 'Críticas', tipo: 'numero' },
      { clave: 'duracionacumuladacierreshoras', titulo: 'Cierres (h)', tipo: 'numero' },
      { clave: 'duracionacumuladacierresdias', titulo: 'Cierres (días)', tipo: 'numero' },
      { clave: 'cantidadrutasafectadas', titulo: 'Rutas afect.', tipo: 'numero' },
      { clave: 'rutasafectadas', titulo: 'Rutas afectadas' },
    ],
  },
  {
    codigo: 'rep-b-03', modulo: 'B', autor: 'Aaron Rojas', disponible: true,
    titulo: 'Estado operacional de paradas y transbordos',
    pregunta: '¿Qué paradas están fuera de servicio, en mantenimiento o sin transbordo disponible por afección de tramos adyacentes?',
    roles: ['admin', 'institucion', 'funcionario', 'guia'],
    columnas: [
      { clave: 'codigoparada', titulo: 'Código' },
      { clave: 'nombre', titulo: 'Parada' },
      { clave: 'modalidad', titulo: 'Modalidad' },
      { clave: 'tarifabasica', titulo: 'Tarifa', tipo: 'dinero' },
      { clave: 'nivelaccesibilidad', titulo: 'Accesibilidad' },
      { clave: 'estadooperativo', titulo: 'Estado operativo' },
      { clave: 'disponibletransbordo', titulo: 'Transbordo', tipo: 'logico' },
      { clave: 'motivoafectacion', titulo: 'Motivo de afectación' },
      { clave: 'equipamiento', titulo: 'Equipamiento' },
      { clave: 'tramoscierretotal', titulo: 'Cierre total', tipo: 'numero' },
      { clave: 'tramoscierreparcial', titulo: 'Cierre parcial', tipo: 'numero' },
      { clave: 'tramosconincidenciaactiva', titulo: 'Inc. activas', tipo: 'numero' },
      { clave: 'tramosafectados', titulo: 'Tramos afectados' },
      { clave: 'cantidadrutasvinculadas', titulo: 'Rutas vinc.', tipo: 'numero' },
    ],
  },
  {
    codigo: 'rep-b-04', modulo: 'B', autor: 'Aaron Rojas', disponible: true,
    titulo: 'Demanda y uso de rutas por categoría',
    pregunta: '¿Qué rutas fijas o dinámicas concentran más recorridos completados y mejores valoraciones según categoría y dificultad?',
    roles: ['admin', 'institucion', 'funcionario', 'guia'],
    columnas: [
      { clave: 'estado', titulo: 'Estado' },
      { clave: 'municipio', titulo: 'Municipio' },
      { clave: 'categoria', titulo: 'Categoría' },
      { clave: 'nombreruta', titulo: 'Ruta' },
      { clave: 'tiporuta', titulo: 'Tipo' },
      { clave: 'niveldificultad', titulo: 'Dificultad' },
      { clave: 'duracionestimada', titulo: 'Duración (min)', tipo: 'numero' },
      { clave: 'totaletapas', titulo: 'Etapas', tipo: 'numero' },
      { clave: 'totalhitos', titulo: 'Hitos', tipo: 'numero' },
      { clave: 'totalparadas', titulo: 'Paradas', tipo: 'numero' },
      { clave: 'recorridostotales', titulo: 'Recorridos', tipo: 'numero' },
      { clave: 'recorridoscompletados', titulo: 'Completados', tipo: 'numero' },
      { clave: 'porcentajefinalizacion', titulo: '% finaliz.', tipo: 'porcentaje' },
      { clave: 'calificacionpromedio', titulo: 'Calificación', tipo: 'numero' },
      { clave: 'seguridadpromedio', titulo: 'Seguridad', tipo: 'numero' },
    ],
  },
]

export function buscarReporte(codigo: string): Reporte | undefined {
  return REPORTES.find((r) => r.codigo === codigo)
}
