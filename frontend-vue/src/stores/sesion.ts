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
  token: string
  expiraEn?: number
}

const CLAVE = 'rutasvenezuela.sesion'

function leer(): Usuario | null {
  try {
    const t = sessionStorage.getItem(CLAVE) ?? localStorage.getItem(CLAVE)
    if (!t) return null
    const u = JSON.parse(t) as Usuario
    // Si no tiene token JWT o ya venció (límite 8 h), se descarta la sesión guardada.
    if (!u.token) return null
    if (u.expiraEn && Math.floor(Date.now() / 1000) >= u.expiraEn) {
      sessionStorage.removeItem(CLAVE)
      localStorage.removeItem(CLAVE)
      return null
    }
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
      expiraEn: r.expiraen ? Number(r.expiraen) : undefined,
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
