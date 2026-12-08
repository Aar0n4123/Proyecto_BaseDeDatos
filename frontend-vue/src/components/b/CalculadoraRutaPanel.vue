<script setup lang="ts">
// M-42 · VA-B-02 · Calculadora dinámica de ruta (desglose por etapa y acumulados) · Autoría: Aaron Rojas
import { computed, ref, watch } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { dinero, hora, numero } from '@/lib/formato'
import type { Columna } from '@/config/reportes'
import {
  claveRuta, desnivelTexto, distanciaTexto, duracionTexto, parseClaveRuta, tonoDificultad,
  type Fila, type RutaClave, type RutaResumen,
} from '@/lib/moduloB'
import TablaDatos from '@/components/TablaDatos.vue'
import Kpi from '@/components/Kpi.vue'
import Icono from '@/components/Icono.vue'

const props = defineProps<{
  rutas: RutaResumen[]
  rutaInicial?: RutaClave | null
  puedeEditar?: (r: RutaResumen) => boolean
}>()

const emit = defineEmits<{
  abrirServicios: [clave: RutaClave]
  abrirParadas: [clave: RutaClave]
  editarEtapas: [clave: RutaClave]
}>()

const rutaSel = ref('')
const cargando = ref(false)
const resumen = ref<RutaResumen | null>(null)
const categorias = ref<string[]>([])
const preferencias = ref<string[]>([])
const filas = ref<Fila[]>([])

const columnas: Columna[] = [
  { clave: 'numeroorden', titulo: 'Orden', tipo: 'numero' },
  { clave: 'tipoetapa', titulo: 'Tipo' },
  { clave: 'nombrepunto', titulo: 'Hito / Parada' },
  { clave: 'modalidadparada', titulo: 'Modalidad' },
  { clave: 'tiempotrasladomin', titulo: 'Traslado (min)', tipo: 'numero' },
  { clave: 'tiempopermanenciamin', titulo: 'Permanencia (min)', tipo: 'numero' },
  { clave: 'tiempoetapamin', titulo: 'Etapa (min)', tipo: 'numero' },
  { clave: 'tiempoacumuladomin', titulo: 'Acumulado (min)', tipo: 'numero' },
  { clave: 'distanciaetapametros', titulo: 'Dist. etapa (m)', tipo: 'numero' },
  { clave: 'distanciaacumuladametros', titulo: 'Dist. acum. (m)', tipo: 'numero' },
  { clave: 'desniveletapametros', titulo: 'Desnivel (m)', tipo: 'numero' },
  { clave: 'costoetapa', titulo: 'Costo etapa', tipo: 'dinero' },
  { clave: 'costoacumulado', titulo: 'Costo acum.', tipo: 'dinero' },
  { clave: 'tramosrecorridos', titulo: 'Tramos transitados (TRANSITA)' },
]

watch(
  () => props.rutaInicial,
  (ini) => {
    if (ini) {
      rutaSel.value = `${ini.estado}|${ini.municipio}|${ini.ruta}`
      calcular()
    }
  },
  { immediate: true },
)

watch(
  () => props.rutas,
  (lista) => {
    if (!rutaSel.value && lista.length) {
      rutaSel.value = claveRuta(lista[0]!)
      calcular()
    }
  },
  { immediate: true },
)

const totales = computed(() => {
  const ultima = filas.value[filas.value.length - 1]
  const desnivelNeto = filas.value.reduce((a, f) => a + Number(f.desniveletapametros ?? 0), 0)
  return {
    tiempoMin: Number(ultima?.tiempoacumuladomin ?? resumen.value?.duracionestimada ?? 0),
    distanciaM: Number(ultima?.distanciaacumuladametros ?? resumen.value?.distanciatotalmetros ?? 0),
    costo: Number(ultima?.costoacumulado ?? resumen.value?.costobaseparadas ?? 0),
    desnivel: desnivelNeto,
  }
})

const claveActual = computed(() => parseClaveRuta(rutaSel.value))

async function calcular() {
  const clave = parseClaveRuta(rutaSel.value)
  if (!clave) return
  cargando.value = true
  try {
    const { data } = await http.get('/b/rutas/detalle', { params: clave })
    resumen.value = (data.resumen ?? null) as RutaResumen | null
    categorias.value = data.categorias ?? []
    preferencias.value = data.preferenciasTransporte ?? []
    filas.value = data.calculadora ?? []
  } catch (e) {
    avisar(mensajeError(e), 'error')
    resumen.value = null
    filas.value = []
  } finally {
    cargando.value = false
  }
}

defineExpose({ calcular })
</script>

<template>
  <div class="pila">
    <section class="tarjeta">
      <div class="tarjeta-cab">
        <div>
          <h2><span class="pastilla-rep">VA-B-02</span> Calculadora dinámica de ruta (M-42)</h2>
          <small>Desglosa etapa por etapa el tiempo de traslado y permanencia (RE-26), distancia de tramos transitados, desnivel acumulado (RE-27) y tarifa base de paradas.</small>
        </div>
      </div>

      <div class="barra-sel">
        <div class="campo">
          <label>Selecciona la ruta a calcular</label>
          <select v-model="rutaSel" @change="calcular">
            <option value="" disabled>Selecciona una ruta…</option>
            <option v-for="r in rutas" :key="claveRuta(r)" :value="claveRuta(r)">
              {{ r.nombreruta }} · {{ r.nombremunicipio }}, {{ r.nombreestado }} ({{ r.tiporuta }})
            </option>
          </select>
        </div>

        <div class="fila envolver botones">
          <button type="button" class="boton" :disabled="cargando || !rutaSel" @click="calcular">
            <Icono nombre="refrescar" :tam="15" />Recalcular
          </button>
          <button v-if="claveActual" type="button" class="boton secundario" @click="emit('abrirServicios', claveActual)">
            <Icono nombre="servicios" :tam="15" />Servicios (CON-03)
          </button>
          <button v-if="claveActual" type="button" class="boton secundario" @click="emit('abrirParadas', claveActual)">
            <Icono nombre="bus" :tam="15" />Paradas y vías (CON-06)
          </button>
          <button v-if="claveActual && resumen && puedeEditar?.(resumen)" type="button" class="boton oro"
                  @click="emit('editarEtapas', claveActual)">
            <Icono nombre="ruta" :tam="15" />Editar etapas (REQ-B-05)
          </button>
        </div>
      </div>
    </section>

    <template v-if="resumen">
      <!-- Ficha de metadatos de la ruta -->
      <section class="tarjeta ficha-ruta">
        <div class="fila entre envolver">
          <div>
            <h3>{{ resumen.nombreruta }}</h3>
            <small class="tenue">
              {{ resumen.nombremunicipio }}, {{ resumen.nombreestado }}
              · Inicio recomendado: <b>{{ hora(resumen.mejorhorarioinicio) }}</b>
              <span v-if="resumen.curadorocreador"> · {{ resumen.tiporuta === 'fija' ? 'Curador' : 'Creador' }}: <b>{{ resumen.curadorocreador }}</b></span>
            </small>
          </div>
          <div class="fila envolver">
            <span class="chip" :class="resumen.tiporuta === 'fija' ? 'azul' : 'morado'">Ruta {{ resumen.tiporuta }}</span>
            <span class="chip punto" :class="tonoDificultad(resumen.niveldificultad)">Dificultad {{ resumen.niveldificultad }}</span>
            <span class="chip borde">{{ resumen.totaletapas }} etapas ({{ resumen.totalhitos }} hitos · {{ resumen.totalparadas }} paradas)</span>
          </div>
        </div>

        <div v-if="categorias.length || preferencias.length" class="fila envolver chips-meta">
          <span v-for="c in categorias" :key="c" class="chip azul"><Icono nombre="tag" :tam="11" />{{ c }}</span>
          <span v-for="p in preferencias" :key="p" class="chip cielo"><Icono nombre="bus" :tam="11" />{{ p }}</span>
        </div>
      </section>

      <!-- KPIs derivados -->
      <section class="kpis">
        <Kpi icono="reloj" tono="azul" :valor="duracionTexto(totales.tiempoMin)" etiqueta="Duración total (RE-26)"
             :chip="`${numero(totales.tiempoMin)} min`" chip-tono="azul" />
        <Kpi icono="tramo" tono="verde" :valor="distanciaTexto(totales.distanciaM)" etiqueta="Distancia transitada"
             :chip="`${numero(totales.distanciaM, 0)} m`" chip-tono="verde" />
        <Kpi icono="montana" tono="cielo" :valor="desnivelTexto(totales.desnivel)" etiqueta="Desnivel neto (RE-27)" />
        <Kpi icono="dinero" tono="oro" :valor="dinero(totales.costo)" etiqueta="Costo base en paradas" />
      </section>

      <!-- Línea de etapas visual -->
      <section v-if="filas.length" class="tarjeta">
        <div class="tarjeta-cab">
          <div>
            <h3>Secuencia de etapas e itinerario</h3>
            <small>Recorrido paso a paso con tiempos parciales y tramos recorridos</small>
          </div>
        </div>
        <ol class="linea-etapas">
          <li v-for="e in filas" :key="Number(e.numeroorden)" class="paso-item">
            <span class="num-orden">{{ e.numeroorden }}</span>
            <div class="paso-cuerpo">
              <div class="fila entre envolver">
                <div class="fila">
                  <span class="chip" :class="e.tipoetapa === 'hito' ? 'azul' : 'oro'">
                    <Icono :nombre="e.tipoetapa === 'hito' ? 'hito' : 'bus'" :tam="12" />{{ e.tipoetapa }}
                  </span>
                  <strong>{{ e.nombrepunto }}</strong>
                  <small v-if="e.modalidadparada" class="tenue">({{ e.modalidadparada }})</small>
                </div>
                <div class="fila peq tenue">
                  <span>Traslado {{ e.tiempotrasladomin }} min · Estancia {{ e.tiempopermanenciamin }} min</span>
                  <span class="chip borde">Acum. {{ duracionTexto(e.tiempoacumuladomin) }}</span>
                  <span v-if="Number(e.costoetapa) > 0" class="chip verde">{{ dinero(e.costoetapa) }}</span>
                </div>
              </div>
              <small v-if="e.tramosrecorridos" class="tramos-txt">
                <Icono nombre="tramo" :tam="12" /> {{ e.tramosrecorridos }} · {{ distanciaTexto(e.distanciaetapametros) }} · Desnivel {{ desnivelTexto(e.desniveletapametros) }}
              </small>
            </div>
          </li>
        </ol>
      </section>

      <!-- Tabla detallada con paginado, búsqueda, ordenamiento y CSV/PDF -->
      <section class="tarjeta">
        <div class="tarjeta-cab">
          <div>
            <h3>Tabla de desglose etapa por etapa</h3>
            <small>Incluye acumulados de tiempo, distancia y costo con exportación CSV/PDF</small>
          </div>
        </div>
        <p v-if="cargando" class="cargando">Calculando métricas de la ruta…</p>
        <TablaDatos v-else :filas="filas" :columnas="columnas" :titulo="`VA-B-02_${resumen.nombreruta}`" />
      </section>
    </template>

    <p v-else-if="cargando" class="cargando">Cargando calculadora de ruta…</p>
    <p v-else class="tarjeta vacio">Selecciona una ruta para visualizar su calculadora dinámica.</p>
  </div>
</template>

<style scoped>
.barra-sel { display: grid; grid-template-columns: minmax(280px, 1fr) auto; gap: 12px; align-items: end; }
.ficha-ruta { display: flex; flex-direction: column; gap: 10px; }
.chips-meta { gap: 6px; padding-top: 8px; border-top: 1px solid var(--borde); }
.linea-etapas { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 10px; }
.paso-item { display: flex; gap: 12px; align-items: flex-start; padding: 10px 12px; border: 1px solid var(--borde); border-radius: 10px; background: #fafbfe; }
.num-orden { width: 26px; height: 26px; border-radius: 50%; background: var(--primario); color: #fff; font-weight: 700; font-size: 12px;
  display: grid; place-items: center; flex-shrink: 0; margin-top: 1px; }
.paso-cuerpo { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 5px; }
.tramos-txt { display: inline-flex; align-items: center; gap: 5px; color: var(--tenue); font-size: 12px; }
@media (max-width: 960px) { .barra-sel { grid-template-columns: 1fr; } }
</style>
