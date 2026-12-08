<script setup lang="ts">
// M-39 (REQ-B-02) · Gestión y consulta de vínculos de Parada: asociada_a (tramos) y cercana_a (hitos) · Autoría: Aaron Rojas
import { computed, onMounted, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { dinero, hora, numero } from '@/lib/formato'
import type { Columna } from '@/config/reportes'
import {
  claveHito, claveTramo, haversineMetros, parseClaveHito, resumenEquipamiento,
  tonoAccesibilidad, tonoEstadoParada, tonoEstadoTramo,
  type CatalogosB, type Fila, type HitoCat, type HitoCercanoDetalle, type ParadaDetalle, type TramoRed,
} from '@/lib/moduloB'
import Modal from '@/components/Modal.vue'
import TablaDatos from '@/components/TablaDatos.vue'
import Icono from '@/components/Icono.vue'

interface HitoEditItem {
  clave: string
  estado: string
  municipio: string
  parroquia: string
  nombre: string
  distanciaCaminando: number
  estadoOperativoHito?: string
}

const props = withDefaults(defineProps<{
  codigoParada: string
  soloLectura: boolean
  seccionInicial?: 'tramos' | 'hitos'
  catalogos: CatalogosB | null
  tramos: TramoRed[]
}>(), { seccionInicial: 'tramos' })

const emit = defineEmits<{
  cerrar: []
  actualizado: [codigoParada: string]
}>()

const seccion = ref<'tramos' | 'hitos'>(props.seccionInicial)
const cargando = ref(false)
const guardando = ref(false)
const error = ref('')
const detalle = ref<ParadaDetalle | null>(null)

// Estado editable para asociada_a
const busquedaTramo = ref('')
const tramosClaves = ref<string[]>([])

// Estado editable para cercana_a
const estadoFiltroHito = ref('')
const hitoAgregar = ref('')
const distAgregar = ref(150)
const hitosLista = ref<HitoEditItem[]>([])

const mapaTramos = computed(() => {
  const m = new Map<string, TramoRed>()
  for (const t of props.tramos) m.set(claveTramo(t.codigovia, t.numerotramo), t)
  return m
})

const tramosFiltrados = computed(() => {
  const q = busquedaTramo.value.trim().toLowerCase()
  if (!q) return props.tramos
  return props.tramos.filter((t) =>
    `${t.codigovia} ${t.nombrevia} ${t.numerotramo} ${t.estadooperativo} ${t.codigonodoinicio} ${t.codigonodofin}`
      .toLowerCase()
      .includes(q),
  )
})

const tramosSeleccionadosObj = computed(() =>
  tramosClaves.value.map((k) => mapaTramos.value.get(k)).filter((t): t is TramoRed => !!t),
)

const cierresTotalesSel = computed(() =>
  tramosSeleccionadosObj.value.filter((t) => t.estadooperativo === 'cierre total').length,
)

const transbordoSimulado = computed(() => {
  if (!detalle.value) return false
  return (
    detalle.value.estadooperativo === 'activa' &&
    tramosSeleccionadosObj.value.length > 0 &&
    cierresTotalesSel.value === 0
  )
})

const cumpleRrb05c = computed(() => tramosSeleccionadosObj.value.length >= 1)
const cumpleRrb14a = computed(() => {
  if (!detalle.value || detalle.value.estadooperativo !== 'activa') return true
  return tramosSeleccionadosObj.value.some((t) => t.estadooperativo !== 'cierre total')
})

const hitosCatalogoFiltrados = computed<HitoCat[]>(() => {
  const todos = props.catalogos?.hitos ?? []
  const yaIncluidos = new Set(hitosLista.value.map((x) => x.clave))
  return todos.filter((h) => {
    if (yaIncluidos.has(claveHito(h))) return false
    if (estadoFiltroHito.value && h.nombreestado !== estadoFiltroHito.value) return false
    return true
  })
})

const colsTramosLectura: Columna[] = [
  { clave: 'codigovia', titulo: 'Código vía' },
  { clave: 'nombrevia', titulo: 'Vía' },
  { clave: 'numerotramo', titulo: 'Tramo #', tipo: 'numero' },
  { clave: 'estadooperativo', titulo: 'Estado' },
  { clave: 'trazado', titulo: 'Trazado' },
  { clave: 'longitud', titulo: 'Longitud (m)', tipo: 'numero' },
  { clave: 'desnivel', titulo: 'Desnivel (m)', tipo: 'numero' },
  { clave: 'modospermitidos', titulo: 'Modos permitidos' },
  { clave: 'incidenciasactivas', titulo: 'Incidencias', tipo: 'numero' },
]

const colsHitosLectura: Columna[] = [
  { clave: 'nombrehito', titulo: 'Hito turístico' },
  { clave: 'nombreubicacion', titulo: 'Ubicación' },
  { clave: 'distanciacaminando', titulo: 'Distancia a pie (m)', tipo: 'numero' },
  { clave: 'estadooperativohito', titulo: 'Estado hito' },
  { clave: 'libreacceso', titulo: 'Libre acceso', tipo: 'logico' },
]

const filasTramosLectura = computed<Fila[]>(() => (detalle.value?.tramosAsociados ?? []) as unknown as Fila[])
const filasHitosLectura = computed<Fila[]>(() =>
  (detalle.value?.hitosCercanos ?? []).map((h: HitoCercanoDetalle) => ({
    ...h,
    nombreubicacion: `${h.parroquiahito}, ${h.municipiohito} (${h.estadohito})`,
  })),
)

async function cargarDetalle() {
  cargando.value = true
  error.value = ''
  try {
    const { data } = await http.get(`/b/paradas/${encodeURIComponent(props.codigoParada)}`)
    detalle.value = data
    tramosClaves.value = (data?.tramosAsociados ?? []).map((t: TramoRed) => claveTramo(t.codigovia, t.numerotramo))
    hitosLista.value = (data?.hitosCercanos ?? []).map((h: HitoCercanoDetalle) => ({
      clave: `${h.estadohito}|${h.municipiohito}|${h.parroquiahito}|${h.nombrehito}`,
      estado: h.estadohito,
      municipio: h.municipiohito,
      parroquia: h.parroquiahito,
      nombre: h.nombrehito,
      distanciaCaminando: Number(h.distanciacaminando ?? 0),
      estadoOperativoHito: h.estadooperativohito,
    }))
  } catch (e) {
    error.value = mensajeError(e)
  } finally {
    cargando.value = false
  }
}

function sugerirDistanciaHito() {
  if (!detalle.value || !hitoAgregar.value) return
  const h = (props.catalogos?.hitos ?? []).find((x) => claveHito(x) === hitoAgregar.value)
  if (!h) return
  if (detalle.value.latitud !== undefined && detalle.value.longitud !== undefined) {
    distAgregar.value = haversineMetros(
      Number(detalle.value.latitud),
      Number(detalle.value.longitud),
      Number(h.latitud),
      Number(h.longitud),
    )
  }
}

function agregarHito() {
  if (!hitoAgregar.value || distAgregar.value < 0) return
  const parsed = parseClaveHito(hitoAgregar.value)
  if (!parsed) return
  const cat = (props.catalogos?.hitos ?? []).find((x) => claveHito(x) === hitoAgregar.value)
  hitosLista.value.push({
    clave: hitoAgregar.value,
    ...parsed,
    distanciaCaminando: Number(distAgregar.value),
    estadoOperativoHito: cat?.estadooperativo,
  })
  hitoAgregar.value = ''
}

function quitarHito(clave: string) {
  hitosLista.value = hitosLista.value.filter((h) => h.clave !== clave)
}

async function guardarTramos() {
  if (!cumpleRrb05c.value || !cumpleRrb14a.value) return
  guardando.value = true
  error.value = ''
  try {
    const payload = tramosSeleccionadosObj.value.map((t) => ({
      codigoVia: t.codigovia,
      numeroTramo: t.numerotramo,
    }))
    const resp = await http.put(`/b/paradas/${encodeURIComponent(props.codigoParada)}/tramos`, payload)
    avisar(resp.data?.mensaje ?? 'Tramos asociados actualizados.')
    await cargarDetalle()
    emit('actualizado', props.codigoParada)
  } catch (e) {
    error.value = mensajeError(e)
  } finally {
    guardando.value = false
  }
}

async function guardarHitos() {
  if (hitosLista.value.some((h) => !Number.isFinite(h.distanciaCaminando) || h.distanciaCaminando < 0)) {
    error.value = 'Todas las distancias caminando deben ser ≥ 0 metros.'
    return
  }
  guardando.value = true
  error.value = ''
  try {
    const payload = hitosLista.value.map((h) => ({
      estado: h.estado,
      municipio: h.municipio,
      parroquia: h.parroquia,
      nombre: h.nombre,
      distanciaCaminando: Number(h.distanciaCaminando),
    }))
    const resp = await http.put(`/b/paradas/${encodeURIComponent(props.codigoParada)}/hitos-cercanos`, payload)
    avisar(resp.data?.mensaje ?? 'Hitos cercanos actualizados.')
    await cargarDetalle()
    emit('actualizado', props.codigoParada)
  } catch (e) {
    error.value = mensajeError(e)
  } finally {
    guardando.value = false
  }
}

onMounted(cargarDetalle)
</script>

<template>
  <Modal
    :ancho="940"
    :titulo="`${soloLectura ? 'Ficha y vínculos de parada' : 'Gestionar vínculos de parada'} · ${codigoParada}`"
    :subtitulo="detalle ? `${detalle.nombre} · ${detalle.modalidad} · ${hora(detalle.horaapertura)}–${hora(detalle.horacierre)}` : 'Cargando detalles de la parada…'"
    @cerrar="emit('cerrar')"
  >
    <p v-if="cargando" class="cargando">Consultando parada, tramos asociados e hitos cercanos…</p>
    <div v-else class="pila">
      <p v-if="error" class="aviso error" role="alert">
        <Icono nombre="incidencia" :tam="16" /><span>{{ error }}</span>
      </p>

      <!-- Resumen rápido de la parada -->
      <section v-if="detalle" class="ficha-resumen pila">
        <div class="fila envolver">
          <span class="chip punto" :class="tonoEstadoParada(detalle.estadooperativo)">{{ detalle.estadooperativo }}</span>
          <span class="chip" :class="detalle.disponibletransbordo ? 'verde' : 'rojo'">
            Transbordo (RE-24): {{ detalle.disponibletransbordo ? 'Disponible' : 'No disponible' }}
          </span>
          <span class="chip" :class="tonoAccesibilidad(detalle.nivelaccesibilidad)">
            Accesibilidad: {{ detalle.nivelaccesibilidad }}
          </span>
          <span class="chip azul">Tarifa: {{ dinero(detalle.tarifabasica) }}</span>
          <span class="chip borde">Frecuencia: {{ detalle.frecuenciapromedio }} min · Aforo: {{ detalle.aforomaximo }}</span>
        </div>
        <small class="tenue">
          <b>Equipamiento:</b> {{ resumenEquipamiento(detalle) }} ·
          <b>Ubicación 3D:</b> {{ numero(detalle.latitud, 5) }}, {{ numero(detalle.longitud, 5) }} ({{ numero(detalle.elevacion, 1) }} msnm)
        </small>
      </section>

      <!-- Selector de sección -->
      <div class="segmento">
        <button type="button" :class="{ activo: seccion === 'tramos' }" @click="seccion = 'tramos'">
          Tramos asociados · asociada_a ({{ detalle?.tramosAsociados?.length ?? 0 }})
        </button>
        <button type="button" :class="{ activo: seccion === 'hitos' }" @click="seccion = 'hitos'">
          Hitos cercanos · cercana_a ({{ detalle?.hitosCercanos?.length ?? 0 }})
        </button>
      </div>

      <!-- ==================================================== SECCIÓN 1: ASOCIADA_A (TRAMOS) -->
      <template v-if="seccion === 'tramos'">
        <template v-if="soloLectura">
          <TablaDatos
            :filas="filasTramosLectura"
            :columnas="colsTramosLectura"
            :por-pagina="10"
            :titulo="`Parada_${codigoParada}_tramos_asociados`"
            :resaltar="(f) => f.estadooperativo === 'cierre total' || Number(f.incidenciasactivas ?? 0) > 0"
          />
        </template>

        <template v-else>
          <div class="fila entre envolver">
            <div class="fila envolver">
              <span class="chip" :class="cumpleRrb05c ? 'verde' : 'rojo'">
                RR-B-05 c: {{ tramosSeleccionadosObj.length }} tramo(s) asociado(s)
              </span>
              <span class="chip" :class="cumpleRrb14a ? 'verde' : 'rojo'">
                RR-B-14 a: {{ cumpleRrb14a ? 'Acceso transitable garantizado' : 'Parada activa sin tramo abierto' }}
              </span>
              <span class="chip" :class="transbordoSimulado ? 'verde' : 'naranja'">
                Vista previa transbordo (RE-24): {{ transbordoSimulado ? 'Disponible' : 'Restringido' }}
              </span>
            </div>
            <input v-model="busquedaTramo" class="entrada buscador-mini" placeholder="Buscar vía, tramo o nodo…" />
          </div>

          <div class="lista-tramos">
            <label v-for="t in tramosFiltrados" :key="claveTramo(t.codigovia, t.numerotramo)" class="item-tramo">
              <input v-model="tramosClaves" type="checkbox" :value="claveTramo(t.codigovia, t.numerotramo)" />
              <span class="mono fuerte">{{ t.codigovia }} #{{ t.numerotramo }}</span>
              <span class="tenue peq">{{ t.nombrevia }}</span>
              <span class="mono mini tenue">{{ t.codigonodoinicio }}→{{ t.codigonodofin }}</span>
              <span class="mini tenue">{{ numero(t.longitud, 0) }} m</span>
              <span class="chip derecha" :class="tonoEstadoTramo(t.estadooperativo)">{{ t.estadooperativo }}</span>
            </label>
            <p v-if="!tramosFiltrados.length" class="tenue peq vacio-mini">No hay tramos que coincidan con la búsqueda.</p>
          </div>

          <div class="fila derecha">
            <button
              type="button"
              class="boton"
              :disabled="guardando || !cumpleRrb05c || !cumpleRrb14a"
              @click="guardarTramos"
            >
              <Icono nombre="check" :tam="15" />{{ guardando ? 'Guardando…' : 'Guardar tramos asociados' }}
            </button>
          </div>
        </template>
      </template>

      <!-- ==================================================== SECCIÓN 2: CERCANA_A (HITOS) -->
      <template v-else>
        <template v-if="soloLectura">
          <TablaDatos
            :filas="filasHitosLectura"
            :columnas="colsHitosLectura"
            :por-pagina="10"
            :titulo="`Parada_${codigoParada}_hitos_cercanos`"
          />
        </template>

        <template v-else>
          <div class="panel-agregar">
            <div class="campo">
              <label>Filtrar hitos por estado</label>
              <select v-model="estadoFiltroHito">
                <option value="">Todos los estados</option>
                <option v-for="e in catalogos?.estados ?? []" :key="e" :value="e">{{ e }}</option>
              </select>
            </div>
            <div class="campo">
              <label>Hito turístico a vincular</label>
              <select v-model="hitoAgregar" @change="sugerirDistanciaHito">
                <option value="">Selecciona un hito…</option>
                <option v-for="h in hitosCatalogoFiltrados" :key="claveHito(h)" :value="claveHito(h)">
                  {{ h.nombrehito }} — {{ h.nombremunicipio }}, {{ h.nombreestado }}
                </option>
              </select>
            </div>
            <div class="campo">
              <label>Distancia a pie (m)</label>
              <input v-model.number="distAgregar" type="number" step="0.01" min="0" />
            </div>
            <button type="button" class="boton secundario" :disabled="!hitoAgregar" @click="agregarHito">
              <Icono nombre="mas" :tam="14" />Agregar
            </button>
          </div>

          <div v-if="hitosLista.length" class="tabla-marco">
            <table class="tabla">
              <thead>
                <tr>
                  <th>Hito turístico</th>
                  <th>Territorio</th>
                  <th>Estado hito</th>
                  <th style="width: 170px;">Distancia a pie (m)</th>
                  <th style="width: 60px;"></th>
                </tr>
              </thead>
              <tbody>
                <tr v-for="h in hitosLista" :key="h.clave">
                  <td class="fuerte">{{ h.nombre }}</td>
                  <td class="peq tenue">{{ h.parroquia }}, {{ h.municipio }} ({{ h.estado }})</td>
                  <td>
                    <span v-if="h.estadoOperativoHito" class="chip" :class="h.estadoOperativoHito === 'abierto' ? 'verde' : 'naranja'">
                      {{ h.estadoOperativoHito }}
                    </span>
                    <span v-else class="tenue">—</span>
                  </td>
                  <td>
                    <input v-model.number="h.distanciaCaminando" type="number" step="0.01" min="0" class="entrada" />
                  </td>
                  <td>
                    <button type="button" class="boton peligro peq-btn" title="Desvincular hito" @click="quitarHito(h.clave)">
                      <Icono nombre="borrar" :tam="13" />
                    </button>
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
          <p v-else class="vacio">Esta parada no tiene hitos cercanos registrados en <code>cercana_a</code>.</p>

          <div class="fila derecha">
            <button type="button" class="boton" :disabled="guardando" @click="guardarHitos">
              <Icono nombre="check" :tam="15" />{{ guardando ? 'Guardando…' : 'Guardar hitos cercanos' }}
            </button>
          </div>
        </template>
      </template>
    </div>

    <template #pie>
      <button type="button" class="boton secundario" @click="emit('cerrar')">Cerrar</button>
    </template>
  </Modal>
</template>

<style scoped>
.ficha-resumen { padding: 11px 13px; background: #f8f9fc; border: 1px solid var(--borde); border-radius: 10px; }
.buscador-mini { width: 260px; max-width: 100%; padding: 6px 10px; }
.lista-tramos { max-height: 260px; overflow-y: auto; border: 1px solid var(--borde); border-radius: 10px; padding: 6px; background: #fff; display: flex; flex-direction: column; gap: 4px; }
.item-tramo { display: flex; align-items: center; gap: 8px; padding: 7px 9px; border-radius: 7px; cursor: pointer; font-size: 12.5px; }
.item-tramo:hover { background: #f5f7fc; }
.item-tramo input { width: 15px; height: 15px; accent-color: var(--primario); flex-shrink: 0; }
.vacio-mini { padding: 12px; text-align: center; }
.panel-agregar { display: grid; grid-template-columns: 180px minmax(0, 1fr) 150px auto; gap: 10px; align-items: end; padding: 12px; background: #f8f9fc; border: 1px solid var(--borde); border-radius: 10px; }
.peq-btn { padding: 6px 8px; }
@media (max-width: 780px) { .panel-agregar { grid-template-columns: 1fr; } }
</style>
