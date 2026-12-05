// Cliente HTTP común · Autoría: Nadibeth Buiz
// Todas las pantallas llaman al backend con este cliente. El proxy de Vite manda /api al puerto 8081.
import axios from 'axios'

export const http = axios.create({ baseURL: '/api' })

/** Convierte cualquier error en un mensaje legible. Si lo rechazó una regla de la base
 *  (trigger o CHECK), el backend devuelve {"error": "RR-…: …"} y se muestra tal cual. */
export function mensajeError(e: unknown): string {
  const err = e as { response?: { data?: { error?: string } }; message?: string }
  if (err?.response?.data?.error) return err.response.data.error
  if (err?.response) return 'El servidor respondió con un error.'
  return 'No se pudo conectar con el servidor. ¿Está encendido el backend (puerto 8081)?'
}
