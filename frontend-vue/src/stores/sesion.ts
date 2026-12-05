// Sesión del usuario conectado · Autoría: Nadibeth Buiz
// Por defecto se guarda en sessionStorage (dura mientras la pestaña esté abierta).
// Con «Recordarme» se guarda en localStorage y sobrevive a cerrar el navegador.
import { reactive, computed } from 'vue'

export type TipoActor = 'visitante' | 'guia' | 'comercio' | 'institucion' | 'funcionario'

export interface Usuario {
  idUsuario: number
  tipoActor: TipoActor
  identificador: string
  nombre: string
}

const CLAVE = 'rutasvenezuela.sesion'

function leer(): Usuario | null {
  try {
    const t = sessionStorage.getItem(CLAVE) ?? localStorage.getItem(CLAVE)
    return t ? (JSON.parse(t) as Usuario) : null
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
    estado.usuario = {
      idUsuario: Number(r.idusuario),
      tipoActor: String(r.tipoactor) as TipoActor,
      identificador: String(r.identificador),
      nombre: String(r.nombre),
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
}
