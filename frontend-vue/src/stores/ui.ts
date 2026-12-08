// Estado compartido de la interfaz · Autoría: Nadibeth Buiz
//  · busqueda: lo que se escribe en el buscador de la barra superior (cada pantalla decide qué filtra).
//  · avisos: mensajes breves (toasts) de éxito o error que aparecen abajo a la derecha.
import { reactive } from 'vue'

export interface AvisoUI { id: number; tipo: 'exito' | 'error' | 'info'; texto: string }

export const ui = reactive({
  busqueda: '',
  avisos: [] as AvisoUI[],
  /** Contador reactivo para sincronizar la campana de AppLayout tras leer notificaciones en M-45. */
  notifsTick: 0,
})

export function notificarCambioNotifs() {
  ui.notifsTick++
}

let siguiente = 1

export function avisar(texto: string, tipo: AvisoUI['tipo'] = 'exito', ms = 4200) {
  const id = siguiente++
  ui.avisos.push({ id, tipo, texto })
  setTimeout(() => {
    const i = ui.avisos.findIndex((a) => a.id === id)
    if (i >= 0) ui.avisos.splice(i, 1)
  }, ms)
}
