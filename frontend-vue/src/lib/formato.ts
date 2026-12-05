// Formatos comunes de la interfaz · Autoría: Nadibeth Buiz
// Montos en dólares, fechas en formato venezolano (DD/MM/AAAA) e iniciales para avatares.

const DIAS = ['domingo', 'lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado']
const DIAS_CORTOS = ['Dom', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb']
const MESES = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre']
const MESES_CORTOS = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic']

export { DIAS, DIAS_CORTOS, MESES, MESES_CORTOS }

export function dinero(v: unknown, decimales = 2): string {
  const n = Number(v ?? 0)
  return '$ ' + n.toLocaleString('es-VE', { minimumFractionDigits: decimales, maximumFractionDigits: decimales })
}

export function numero(v: unknown, decimales = 0): string {
  return Number(v ?? 0).toLocaleString('es-VE', { minimumFractionDigits: decimales, maximumFractionDigits: decimales })
}

/** Convierte '2026-12-08', '2026-12-08T09:00' o Date en Date local (sin corrimiento de zona). */
export function aFecha(v: unknown): Date | null {
  if (!v) return null
  if (v instanceof Date) return v
  const s = String(v)
  const m = s.match(/^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2}):(\d{2})(?::(\d{2}))?)?/)
  if (!m) return null
  return new Date(+m[1]!, +m[2]! - 1, +m[3]!, +(m[4] ?? 0), +(m[5] ?? 0), +(m[6] ?? 0))
}

const d2 = (n: number) => String(n).padStart(2, '0')

export function fecha(v: unknown): string {
  const f = aFecha(v)
  return f ? `${d2(f.getDate())}/${d2(f.getMonth() + 1)}/${f.getFullYear()}` : '—'
}

export function hora(v: unknown): string {
  if (v && /^\d{2}:\d{2}/.test(String(v))) return String(v).slice(0, 5)
  const f = aFecha(v)
  return f ? `${d2(f.getHours())}:${d2(f.getMinutes())}` : '—'
}

export function fechaHora(v: unknown): string {
  return aFecha(v) ? `${fecha(v)} · ${hora(v)}` : '—'
}

export function fechaCorta(v: unknown): string {
  const f = aFecha(v)
  return f ? `${d2(f.getDate())}/${d2(f.getMonth() + 1)}` : '—'
}

export function fechaLarga(v: unknown = new Date()): string {
  const f = aFecha(v)
  if (!f) return '—'
  const t = `${DIAS[f.getDay()]} ${f.getDate()} de ${MESES[f.getMonth()]} de ${f.getFullYear()}`
  return t.charAt(0).toUpperCase() + t.slice(1)
}

export function isoFecha(f: Date): string {
  return `${f.getFullYear()}-${d2(f.getMonth() + 1)}-${d2(f.getDate())}`
}

export function isoFechaHora(f: Date): string {
  return `${isoFecha(f)}T${d2(f.getHours())}:${d2(f.getMinutes())}:00`
}

/** «hace 40 min», «hace 2 h», «hace 3 d» */
export function haceCuanto(v: unknown): string {
  const f = aFecha(v)
  if (!f) return ''
  const min = Math.max(0, Math.round((Date.now() - f.getTime()) / 60000))
  if (min < 60) return `hace ${min} min`
  const h = Math.round(min / 60)
  if (h < 48) return `hace ${h} h`
  return `hace ${Math.round(h / 24)} d`
}

export function mesNombre(ym: string): string {
  const [a, m] = ym.split('-')
  return `${MESES[Number(m) - 1] ?? ym} ${a ?? ''}`.trim()
}

export function mesCorto(ym: string): string {
  return MESES_CORTOS[Number(ym.split('-')[1]) - 1] ?? ym
}

export function iniciales(nombre: string | undefined | null): string {
  if (!nombre) return '?'
  const p = nombre.replace(/[.,]/g, ' ').split(/\s+/).filter((x) => x && !/^(de|del|la|las|los|y|c\.?a\.?|s\.?a\.?)$/i.test(x))
  return ((p[0]?.[0] ?? '') + (p[1]?.[0] ?? '')).toUpperCase() || '?'
}

const COLORES = ['#e88a1a', '#1e3a8a', '#16a34a', '#e07a2e', '#2563eb', '#7c3aed', '#0e7490', '#c0262d', '#475569', '#b45309']

export function colorDe(texto: string | undefined | null): string {
  let h = 0
  for (const c of texto ?? '') h = (h * 31 + c.charCodeAt(0)) >>> 0
  return COLORES[h % COLORES.length]!
}

export function capital(s: string | null | undefined): string {
  return s ? s.charAt(0).toUpperCase() + s.slice(1) : ''
}
