// Cliente HTTP común · Autoría: Nadibeth Buiz (integración con la Capa 1 de seguridad de Aaron Rojas)
// Todas las pantallas llaman al backend con este cliente. El proxy de Vite manda /api al puerto 8081.
//  · Cada petición lleva «Authorization: Bearer <token>» (JWT HS256 de 8 h que emite el login).
//  · Si el backend responde 401 (token vencido o inválido) se cierra la sesión y se vuelve al login.
import axios from 'axios'
import { sesion } from '@/stores/sesion'

export const http = axios.create({ baseURL: '/api' })

http.interceptors.request.use((config) => {
  const token = sesion.token
  if (token) config.headers.set('Authorization', `Bearer ${token}`)
  return config
})

http.interceptors.response.use(
  (r) => r,
  (error) => {
    const url = String(error?.config?.url ?? '')
    const publica = url.startsWith('/auth/login') || url.startsWith('/publico/')
    if (error?.response?.status === 401 && !publica && sesion.usuario) {
      sesion.cerrar()
      window.location.assign('/login?expirada=1')
    }
    return Promise.reject(error)
  },
)

/** Convierte cualquier error en un mensaje legible. Si lo rechazó una regla de la base
 *  (trigger, CHECK o política de seguridad), el backend devuelve {"error": "…"} y se muestra tal cual. */
export function mensajeError(e: unknown): string {
  const err = e as { response?: { status?: number; data?: { error?: string } }; message?: string }
  if (err?.response?.data?.error) return err.response.data.error
  if (err?.response?.status === 403) return 'No tienes permiso para realizar esta operación.'
  if (err?.response) return 'El servidor respondió con un error.'
  return 'No se pudo conectar con el servidor. ¿Está encendido el backend (puerto 8081)?'
}
