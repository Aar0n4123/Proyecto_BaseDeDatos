// Tipos, helpers y validadores del Módulo B (Rutas, red vial, paradas, consultas y calculadora) · Autoría: Aaron Rojas
import { numero } from '@/lib/formato'

export type Fila = Record<string, unknown>

export interface MunicipioCat {
  nombreestado: string
  nombremunicipio: string
}

export interface ParroquiaCat {
  nombreestado: string
  nombremunicipio: string
  nombreparroquia: string
}

export interface CategoriaCat {
  nombrecategoria: string
  descripcion?: string | null
}

export interface HitoCat {
  nombreestado: string
  nombremunicipio: string
  nombreparroquia: string
  nombrehito: string
  estadooperativo: string
  libreacceso: boolean
  latitud: number
  longitud: number
  elevacion: number
}

export interface CatalogosB {
  estados: string[]
  municipios: MunicipioCat[]
  parroquias: ParroquiaCat[]
  categorias: CategoriaCat[]
  hitos: HitoCat[]
  tipologiasServicio: string[]
  dificultadesRuta: string[]
  modosTransporte: string[]
  tiposVia: string[]
  estadosTramo: string[]
  trazadosTramo: string[]
  modalidadesParada: string[]
  nivelesAccesibilidad: string[]
  estadosParada: string[]
  severidadesIncidencia: string[]
  estatusIncidencia: string[]
}

export interface TramoRed {
  codigovia: string
  nombrevia: string
  tipovia: string
  numerotramo: number
  longitud: number
  estadooperativo: string
  trazado: string
  condicionterreno: string
  codigonodoinicio: string
  codigonodofin: string
  desnivel: number
  pendienteporcentaje: number | null
  modospermitidos: string | null
  incidenciasactivas?: number
}

export interface ParadaResumen {
  codigoparada: string
  nombre: string
  modalidad: string
  tarifabasica: number
  nivelaccesibilidad: string
  estadooperativo: string
  disponibletransbordo: boolean
  horaapertura?: string
  horacierre?: string
}

export interface RutaResumen {
  nombreestado: string
  nombremunicipio: string
  nombreruta: string
  mejorhorarioinicio: string
  niveldificultad: string
  tiporuta: string
  expertocurador?: string | null
  creadortipodocumento?: string | null
  creadornumerodocumento?: string | null
  creadornombre?: string | null
  curadorocreador?: string | null
  categorias?: string | null
  preferenciastransporte?: string | null
  duracionestimada: number
  distanciatotalmetros: number
  desnivelnetometros: number
  costobaseparadas: number
  totaletapas: number
  totalhitos: number
  totalparadas: number
  totaltramostransitados: number
}

export interface TramoEtapaForm {
  codigoVia: string
  numeroTramo: number
}

export interface EtapaForm {
  uid: number
  tipoPunto: 'hito' | 'parada'
  hitoClave: string
  codigoParada: string
  tiempoTraslado: number
  tiempoPermanencia: number
  tramos: TramoEtapaForm[]
}

export interface RutaClave {
  estado: string
  municipio: string
  ruta: string
}

export function claveRuta(r: Pick<RutaResumen, 'nombreestado' | 'nombremunicipio' | 'nombreruta'>): string {
  return `${r.nombreestado}|${r.nombremunicipio}|${r.nombreruta}`
}

export function parseClaveRuta(clave: string): RutaClave | null {
  if (!clave) return null
  const [estado, municipio, ruta] = clave.split('|')
  if (!estado || !municipio || !ruta) return null
  return { estado, municipio, ruta }
}

export function claveHito(h: { nombreestado: string; nombremunicipio: string; nombreparroquia: string; nombrehito: string }): string {
  return `${h.nombreestado}|${h.nombremunicipio}|${h.nombreparroquia}|${h.nombrehito}`
}

export function parseClaveHito(clave: string): { estado: string; municipio: string; parroquia: string; nombre: string } | null {
  if (!clave) return null
  const [estado, municipio, parroquia, nombre] = clave.split('|')
  if (!estado || !municipio || !parroquia || !nombre) return null
  return { estado, municipio, parroquia, nombre }
}

export function claveTramo(codigoVia: string, numeroTramo: number): string {
  return `${codigoVia.toUpperCase()}|${numeroTramo}`
}

export function duracionTexto(min: unknown): string {
  const n = Math.round(Number(min ?? 0))
  if (!Number.isFinite(n) || n <= 0) return '0 min'
  const h = Math.floor(n / 60)
  const m = n % 60
  if (h === 0) return `${m} min`
  if (m === 0) return `${h} h`
  return `${h} h ${m} min`
}

export function distanciaTexto(metros: unknown): string {
  const n = Number(metros ?? 0)
  if (!Number.isFinite(n)) return '0 m'
  if (Math.abs(n) >= 1000) return `${numero(n / 1000, 2)} km`
  return `${numero(n, 0)} m`
}

export function desnivelTexto(metros: unknown): string {
  const n = Number(metros ?? 0)
  if (!Number.isFinite(n) || n === 0) return '0 m'
  const signo = n > 0 ? '+' : '−'
  return `${signo}${numero(Math.abs(n), 1)} m`
}

export function tonoDificultad(d: unknown): string {
  const s = String(d ?? '').toLowerCase()
  if (s === 'baja') return 'verde'
  if (s === 'media') return 'naranja'
  if (s === 'alta') return 'rojo'
  return ''
}

export function tonoEstadoTramo(e: unknown): string {
  const s = String(e ?? '').toLowerCase()
  if (s === 'habilitado') return 'verde'
  if (s === 'cierre parcial') return 'naranja'
  if (s === 'cierre total') return 'rojo'
  return ''
}

export function tonoEstadoParada(e: unknown): string {
  const s = String(e ?? '').toLowerCase()
  if (s === 'activa') return 'verde'
  if (s === 'en mantenimiento') return 'naranja'
  if (s === 'fuera de servicio') return 'rojo'
  return ''
}

/** Verifica RR-B-08 (bidireccional): dos tramos consecutivos comparten al menos un nodo extremo. */
export function tramosConectados(a: TramoRed | undefined, b: TramoRed | undefined): boolean {
  if (!a || !b) return false
  return (
    a.codigonodoinicio === b.codigonodoinicio ||
    a.codigonodoinicio === b.codigonodofin ||
    a.codigonodofin === b.codigonodoinicio ||
    a.codigonodofin === b.codigonodofin
  )
}

/** Valida continuidad RR-B-08 en la secuencia de tramos de una etapa y devuelve los índices rotos. */
export function indicesContinuidadRota(tramos: TramoEtapaForm[], mapaTramos: Map<string, TramoRed>): number[] {
  const rotos: number[] = []
  for (let i = 1; i < tramos.length; i++) {
    const prev = tramos[i - 1]!
    const curr = tramos[i]!
    const ta = mapaTramos.get(claveTramo(prev.codigoVia, prev.numeroTramo))
    const tb = mapaTramos.get(claveTramo(curr.codigoVia, curr.numeroTramo))
    if (!tramosConectados(ta, tb)) rotos.push(i)
  }
  return rotos
}

/** Verifica si una etapa tiene tramos repetidos (PK de transita: CodigoVia + NumeroTramo por etapa). */
export function tieneTramosDuplicados(tramos: TramoEtapaForm[]): boolean {
  const vistos = new Set<string>()
  for (const t of tramos) {
    const k = claveTramo(t.codigoVia, t.numeroTramo)
    if (vistos.has(k)) return true
    vistos.add(k)
  }
  return false
}
