// Sesión del usuario conectado · Autoría: Nadibeth Buiz
// Se guarda en sessionStorage: dura mientras la pestaña esté abierta y se borra al cerrarla.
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
    const t = sessionStorage.getItem(CLAVE)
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
  iniciar(r: Record<string, unknown>) {
    estado.usuario = {
      idUsuario: Number(r.idusuario),
      tipoActor: String(r.tipoactor) as TipoActor,
      identificador: String(r.identificador),
      nombre: String(r.nombre),
    }
    try {
      sessionStorage.setItem(CLAVE, JSON.stringify(estado.usuario))
    } catch {
      /* el navegador no permite guardar: la sesión dura hasta recargar */
    }
  },
  cerrar() {
    estado.usuario = null
    try {
      sessionStorage.removeItem(CLAVE)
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
