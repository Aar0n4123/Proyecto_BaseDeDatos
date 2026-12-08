// Sesión del usuario conectado · Autoría: Nadibeth Buiz (base) / Aaron Rojas (JWT + roles admin y auditor)
// Por defecto se guarda en sessionStorage (dura mientras la pestaña esté abierta).
// Con «Recordarme» se guarda en localStorage y sobrevive a cerrar el navegador.
import { reactive, computed } from 'vue'

export type TipoActor =
  | 'visitante'
  | 'guia'
  | 'comercio'
  | 'institucion'
  | 'funcionario'
  | 'admin'
  | 'auditor'

export interface Usuario {
  idUsuario: number
  tipoActor: TipoActor
  rolBd: string
  identificador: string
  nombre: string
  /** JWT firmado por el backend (Capa 1 de seguridad, Aaron Rojas) y su vencimiento (segundos Unix). */
  token: string
  expiraEn: number
}

const CLAVE = 'rutasvenezuela.sesion'

function leer(): Usuario | null {
  try {
    const t = sessionStorage.getItem(CLAVE) ?? localStorage.getItem(CLAVE)
    const u = t ? (JSON.parse(t) as Usuario) : null
    // Sesiones guardadas antes de la seguridad (sin token) o ya vencidas: se pide entrar de nuevo.
    if (!u || !u.token || !u.expiraEn || u.expiraEn * 1000 <= Date.now()) return null
    return u
  } catch {
    return null
  }
}

const estado = reactive<{ usuario: Usuario | null }>({ usuario: leer() })

export const sesion = {
  get usuario() {
    return estado.usuario
  },
  conectado: computed(() => estado.usuario !== null),
  get token() {
    return estado.usuario?.token ?? null
  },
  /** true si el token ya venció (el límite es de 8 horas). */
  vencida() {
    return !!estado.usuario && estado.usuario.expiraEn * 1000 <= Date.now()
  },
  /** Recibe la respuesta del backend (columnas en minúscula, como las devuelve PostgreSQL). */
  iniciar(r: Record<string, unknown>, recordar = false) {
    const tipo = String(r.tipoactor) as TipoActor
    estado.usuario = {
      idUsuario: Number(r.idusuario),
      tipoActor: tipo,
      rolBd: String(r.rolbd ?? `rol_${tipo}`),
      identificador: String(r.identificador),
      nombre: String(r.nombre),
      token: String(r.token ?? ''),
      expiraEn: Number(r.expiraen ?? 0),
    }
    try {
      const datos = JSON.stringify(estado.usuario)
      sessionStorage.setItem(CLAVE, datos)
      if (recordar) localStorage.setItem(CLAVE, datos)
      else localStorage.removeItem(CLAVE)
    } catch {
      /* el navegador no permite guardar: la sesión dura hasta recargar */
    }
  },
  /** Actualiza el nombre visible (por ejemplo, después de editar el perfil). */
  renombrar(nombre: string) {
    if (!estado.usuario) return
    estado.usuario.nombre = nombre
    try {
      const datos = JSON.stringify(estado.usuario)
      sessionStorage.setItem(CLAVE, datos)
      if (localStorage.getItem(CLAVE)) localStorage.setItem(CLAVE, datos)
    } catch { /* sin almacenamiento */ }
  },
  cerrar() {
    estado.usuario = null
    try {
      sessionStorage.removeItem(CLAVE)
      localStorage.removeItem(CLAVE)
    } catch {
      /* nada que borrar */
    }
  },
}

export const NOMBRE_ACTOR: Record<TipoActor, string> = {
  visitante: 'Visitante',
  guia: 'Guía',
  comercio: 'Comercio',
  institucion: 'Institución',
  funcionario: 'Funcionario público',
  admin: 'Administrador',
  auditor: 'Auditor de seguridad',
}
