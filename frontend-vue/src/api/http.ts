// Cliente HTTP común · Autoría: Nadibeth Buiz (base) / Aaron Rojas (JWT Bearer + manejo 401)
// Todas las pantallas llaman al backend con este cliente. El proxy de Vite manda /api al puerto 8081.
import axios from 'axios'
import { sesion } from '@/stores/sesion'

export const http = axios.create({ baseURL: '/api' })

// Adjunta el token JWT en toda petición autenticada (Capa 1).
http.interceptors.request.use((config) => {
  const token = sesion.usuario?.token
  if (token) {
    config.headers = config.headers ?? {}
    config.headers.Authorization = `Bearer ${token}`
  }
  return config
})

// Si el backend devuelve 401 fuera del login (token vencido o inválido), se cierra la sesión.
http.interceptors.response.use(
  (res) => res,
  (error) => {
    const status = error?.response?.status
    const url = String(error?.config?.url ?? '')
    if (status === 401 && !url.includes('/auth/login')) {
      sesion.cerrar()
      if (window.location.pathname !== '/login') {
        window.location.href = '/login'
      }
    }
    return Promise.reject(error)
  },
)

/** Convierte cualquier error en un mensaje legible. Si lo rechazó una regla de la base
 *  (trigger, CHECK o política de seguridad), el backend devuelve {"error": "…"} y se muestra tal cual. */
export function mensajeError(e: unknown): string {
  const err = e as { response?: { data?: { error?: string }; status?: number }; message?: string }
  if (err?.response?.data?.error) return err.response.data.error
  if (err?.response?.status === 403) return 'No tienes permiso para realizar esta operación.'
  if (err?.response?.status === 401) return 'Tu sesión expiró. Inicia sesión nuevamente.'
  if (err?.response) return 'El servidor respondió con un error.'
  return 'No se pudo conectar con el servidor. ¿Está encendido el backend (puerto 8081)?'
}
