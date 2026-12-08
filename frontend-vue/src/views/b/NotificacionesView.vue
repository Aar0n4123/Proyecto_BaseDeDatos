<script setup lang="ts">
// Subfase 7C · Centro de Notificaciones por Usuario (M-45 · VA-B-01)
// Consume GET /api/b/notificaciones, GET /api/b/notificaciones/resumen,
// POST /api/b/notificaciones/{id}/leer y POST /api/b/notificaciones/leer-todas.
// Autoría: Aaron Rojas
import { computed, onMounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { avisar, notificarCambioNotifs, ui } from '@/stores/ui'
import { fechaHora, haceCuanto, numero } from '@/lib/formato'
import type { Columna } from '@/config/reportes'
import {
  etiquetaTipoActorCorto, etiquetaTipoNotificacion, TIPOS_NOTIFICACION, tonoTipoNotificacion,
  type Fila, type NotificacionItem, type NotificacionResumen,
} from '@/lib/moduloB'
import TablaDatos from '@/components/TablaDatos.vue'
import Kpi from '@/components/Kpi.vue'
import Modal from '@/components/Modal.vue'
import Icono from '@/components/Icono.vue'

const router = useRouter()
const esAdmin = computed(() => sesion.usuario?.tipoActor === 'admin')

const notificaciones = ref<NotificacionItem[]>([])
const resumen = ref<NotificacionResumen>({ total: 0, noleidas: 0, leidas: 0 })

const soloNoLeidas = ref(false)
const filtroTipo = ref('')
const filtroIdUsuario = ref('')

const cargando = ref(false)
const marcandoId = ref<number | null>(null)
const marcandoTodas = ref(false)
const error = ref('')

const detalle = ref<NotificacionItem | null>(null)

const columnas = computed<Columna[]>(() => {
  const cols: Columna[] = [
    { clave: 'idnotificacion', titulo: 'ID', tipo: 'numero' },
    { clave: 'estatusetiqueta', titulo: 'Lectura' },
    { clave: 'tipoetiqueta', titulo: 'Tipo de alerta' },
    { clave: 'titulo', titulo: 'Título' },
    { clave: 'mensaje', titulo: 'Mensaje' },
    { clave: 'fechahoraemision', titulo: 'Emisión', tipo: 'fechahora' },
  ]
  if (esAdmin.value && !filtroIdUsuario.value.trim()) {
    cols.splice(3, 0,
      { clave: 'destinatariotxt', titulo: 'Destinatario' },
      { clave: 'actortxt', titulo: 'Actor' },
    )
  }
  return cols
})

function coincideGlobal(texto: string): boolean {
  const q = ui.busqueda.trim().toLowerCase()
  return !q || texto.toLowerCase().includes(q)
}

const filasTabla = computed<Fila[]>(() =>
  notificaciones.value
    .filter((n) => !filtroTipo.value || n.tiponotificacion === filtroTipo.value)
    .map((n) => ({
      ...n,
      estatusetiqueta: n.estatuslectura === 'no leído' ? 'No leído' : 'Leído',
      tipoetiqueta: etiquetaTipoNotificacion(n.tiponotificacion),
      destinatariotxt: n.destinatario ?? (n.idusuario ? `Usuario #${n.idusuario}` : '—'),
      actortxt: etiquetaTipoActorCorto(n.tipoactor),
    }))
    .filter((f) =>
      coincideGlobal(
        `${f.idnotificacion} ${f.titulo} ${f.mensaje} ${f.tiponotificacion} ${f.tipoetiqueta} ${f.estatuslectura} ${f.destinatariotxt}`,
      ),
    ),
)

const alertasIncidencias = computed(() =>
  notificaciones.value.filter((n) => n.tiponotificacion === 'hito_cerrado' || n.tiponotificacion === 'obstáculo_ruta').length,
)

function parametrosConsulta(): Record<string, string | boolean | number> {
  const params: Record<string, string | boolean | number> = {
    soloNoLeidas: soloNoLeidas.value,
  }
  if (esAdmin.value && filtroIdUsuario.value.trim()) {
    const id = Number(filtroIdUsuario.value.trim())
    if (Number.isInteger(id) && id > 0) params.idUsuario = id
  }
  return params
}

async function cargar() {
  cargando.value = true
  error.value = ''
  try {
    const params = parametrosConsulta()
    const paramsResumen: Record<string, number> = {}
    if (typeof params.idUsuario === 'number') paramsResumen.idUsuario = params.idUsuario

    const [listaRes, resRes] = await Promise.all([
      http.get('/b/notificaciones', { params }),
      http.get('/b/notificaciones/resumen', { params: paramsResumen }),
    ])
    notificaciones.value = listaRes.data ?? []
    resumen.value = {
      total: Number(resRes.data?.total ?? 0),
      noleidas: Number(resRes.data?.noleidas ?? 0),
      leidas: Number(resRes.data?.leidas ?? 0),
    }
  } catch (e) {
    error.value = mensajeError(e)
  } finally {
    cargando.value = false
  }
}

async function marcarUna(n: NotificacionItem | Fila) {
  const id = Number(n.idnotificacion)
  if (!id || n.estatuslectura === 'leído') return
  marcandoId.value = id
  try {
    const { data } = await http.post(`/b/notificaciones/${id}/leer`)
    avisar(data?.mensaje ?? `Notificación #${id} marcada como leída.`)
    if (detalle.value?.idnotificacion === id) {
      detalle.value = { ...detalle.value, estatuslectura: 'leído' }
    }
    notificarCambioNotifs()
    await cargar()
  } catch (e) {
    avisar(mensajeError(e), 'error')
  } finally {
    marcandoId.value = null
  }
}

async function marcarTodas() {
  if (resumen.value.noleidas <= 0) return
  marcandoTodas.value = true
  try {
    const { data } = await http.post('/b/notificaciones/leer-todas')
    const cant = Number(data?.actualizadas ?? 0)
    avisar(cant > 0 ? `${cant} notificación${cant === 1 ? '' : 'es'} marcada${cant === 1 ? '' : 's'} como leída${cant === 1 ? '' : 's'}.` : 'Todas tus notificaciones ya estaban leídas.')
    notificarCambioNotifs()
    await cargar()
  } catch (e) {
    avisar(mensajeError(e), 'error')
  } finally {
    marcandoTodas.value = false
  }
}

function abrirDetalle(f: Fila) {
  detalle.value = f as unknown as NotificacionItem
}

function irAIncidencias() {
  detalle.value = null
  router.push('/b/incidencias')
}

function cambiarVistaLeidas(soloPendientes: boolean) {
  soloNoLeidas.value = soloPendientes
  cargar()
}

onMounted(cargar)
</script>

<template>
  <Teleport defer to="#acciones-barra">
    <button type="button" class="boton secundario" :disabled="cargando" @click="cargar">
      <Icono nombre="refrescar" :tam="15" />Actualizar
    </button>
    <button
      type="button"
      class="boton"
      :disabled="marcandoTodas || resumen.noleidas <= 0"
      @click="marcarTodas"
    >
      <Icono nombre="check" :tam="15" />{{ marcandoTodas ? 'Actualizando…' : `Marcar todas leídas (${resumen.noleidas})` }}
    </button>
  </Teleport>

  <div class="pila">
    <p v-if="esAdmin" class="aviso info">
      <Icono nombre="escudo" :tam="16" />
      <span>
        <b>Vista administrativa (VA-B-01):</b> sin filtro de usuario se muestran las últimas 200 notificaciones emitidas en la plataforma; puedes indicar un <code>IdUsuario</code> específico para inspeccionar su bandeja individual.
      </span>
    </p>

    <!-- KPIs -->
    <section class="kpis">
      <Kpi icono="campana" tono="azul" :valor="numero(resumen.total)" etiqueta="Total de notificaciones" />
      <Kpi icono="incidencia" :tono="resumen.noleidas > 0 ? 'rojo' : 'verde'" :valor="numero(resumen.noleidas)"
           etiqueta="Pendientes por leer" />
      <Kpi icono="check" tono="verde" :valor="numero(resumen.leidas)" etiqueta="Marcadas como leídas" />
      <Kpi icono="tramo" tono="naranja" :valor="numero(alertasIncidencias)"
           etiqueta="Alertas de hitos y vías (en vista)" />
    </section>

    <!-- Filtros -->
    <section class="tarjeta">
      <div class="fila entre envolver filtros-notif">
        <div class="segmento">
          <button type="button" :class="{ activo: !soloNoLeidas }" @click="cambiarVistaLeidas(false)">
            Todas ({{ resumen.total }})
          </button>
          <button type="button" :class="{ activo: soloNoLeidas }" @click="cambiarVistaLeidas(true)">
            No leídas ({{ resumen.noleidas }})
          </button>
        </div>

        <form class="fila envolver controles-der" @submit.prevent="cargar">
          <select v-model="filtroTipo" class="entrada sel-tipo" aria-label="Filtrar por tipo de notificación">
            <option value="">Todos los tipos de alerta</option>
            <option v-for="t in TIPOS_NOTIFICACION" :key="t.valor" :value="t.valor">
              {{ t.etiqueta }}
            </option>
          </select>

          <template v-if="esAdmin">
            <input
              v-model="filtroIdUsuario"
              type="number"
              min="1"
              class="entrada in-uid"
              placeholder="IdUsuario (opcional)"
            />
            <button type="submit" class="boton secundario" :disabled="cargando">
              <Icono nombre="buscar" :tam="14" />Aplicar
            </button>
          </template>
        </form>
      </div>
    </section>

    <p v-if="error" class="aviso error" role="alert">
      <Icono nombre="incidencia" :tam="16" /><span>{{ error }}</span>
    </p>

    <!-- Tabla de notificaciones con TablaDatos -->
    <section class="tarjeta">
      <div class="tarjeta-cab">
        <div>
          <h2><Icono nombre="campana" :tam="15" /> Centro de notificaciones (VA-B-01 · M-45)</h2>
          <small>
            Alertas automáticas de cierre de hitos, obstáculos en ruta, vencimiento de credenciales y promociones vigentes. Las filas resaltadas aún no han sido leídas.
          </small>
        </div>
      </div>

      <p v-if="cargando" class="cargando">Consultando bandeja de notificaciones…</p>
      <TablaDatos
        v-else
        :filas="filasTabla"
        :columnas="columnas"
        titulo="RutasVenezuela_notificaciones"
        :resaltar="(f) => f.estatuslectura === 'no leído'"
      >
        <template #acciones="{ fila }">
          <div class="fila acc-celda">
            <button type="button" class="boton secundario peq-btn" title="Ver contenido completo" @click="abrirDetalle(fila)">
              <Icono nombre="ojo" :tam="13" />Ver
            </button>
            <button
              v-if="fila.estatuslectura === 'no leído'"
              type="button"
              class="boton verde peq-btn"
              :disabled="marcandoId === Number(fila.idnotificacion)"
              title="Marcar notificación como leída"
              @click="marcarUna(fila)"
            >
              <Icono nombre="check" :tam="13" />Leída
            </button>
          </div>
        </template>
      </TablaDatos>
    </section>

    <!-- Modal detalle de notificación -->
    <Modal
      v-if="detalle"
      :ancho="560"
      :titulo="detalle.titulo"
      :subtitulo="`Notificación #${detalle.idnotificacion} · ${fechaHora(detalle.fechahoraemision)} (${haceCuanto(detalle.fechahoraemision)})`"
      @cerrar="detalle = null"
    >
      <div class="pila">
        <div class="fila envolver">
          <span class="chip punto" :class="tonoTipoNotificacion(detalle.tiponotificacion)">
            {{ etiquetaTipoNotificacion(detalle.tiponotificacion) }}
          </span>
          <span class="chip" :class="detalle.estatuslectura === 'no leído' ? 'naranja' : 'verde'">
            {{ detalle.estatuslectura === 'no leído' ? 'No leído' : 'Leído' }}
          </span>
          <span v-if="detalle.destinatario" class="chip borde">
            Destinatario: {{ detalle.destinatario }}
          </span>
        </div>

        <p class="mensaje-det">{{ detalle.mensaje }}</p>
      </div>

      <template #pie>
        <button
          v-if="detalle.tiponotificacion === 'hito_cerrado' || detalle.tiponotificacion === 'obstáculo_ruta'"
          type="button"
          class="boton secundario"
          @click="irAIncidencias"
        >
          <Icono nombre="incidencia" :tam="14" />Ir a Incidencias
        </button>
        <button
          v-if="detalle.estatuslectura === 'no leído'"
          type="button"
          class="boton verde"
          :disabled="marcandoId === detalle.idnotificacion"
          @click="marcarUna(detalle)"
        >
          <Icono nombre="check" :tam="14" />Marcar como leída
        </button>
        <button type="button" class="boton secundario" @click="detalle = null">Cerrar</button>
      </template>
    </Modal>
  </div>
</template>

<style scoped>
.filtros-notif { gap: 10px; }
.controles-der { gap: 8px; }
.sel-tipo { width: 220px; }
.in-uid { width: 170px; }
.acc-celda { gap: 4px; flex-wrap: nowrap; }
.peq-btn { padding: 5px 8px; font-size: 11.5px; }
.mensaje-det { padding: 12px; border: 1px solid var(--borde); border-radius: 10px; background: #fafbfe; font-size: 13.5px; color: var(--texto); white-space: pre-wrap; }
</style>
