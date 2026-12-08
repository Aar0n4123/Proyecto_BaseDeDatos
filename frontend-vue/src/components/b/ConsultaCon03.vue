<script setup lang="ts">
// M-11 · CON-03 · Servicios cercanos (Haversine) disponibles a lo largo de una ruta · Autoría: Aaron Rojas
import { computed, ref, watch } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { dinero, numero } from '@/lib/formato'
import type { Columna } from '@/config/reportes'
import {
  claveRuta, parseClaveRuta,
  type CatalogosB, type Fila, type RutaClave, type RutaResumen,
} from '@/lib/moduloB'
import TablaDatos from '@/components/TablaDatos.vue'
import Kpi from '@/components/Kpi.vue'
import Icono from '@/components/Icono.vue'

const props = defineProps<{
  rutas: RutaResumen[]
  catalogos: CatalogosB | null
  rutaInicial?: RutaClave | null
}>()

const rutaSel = ref('')
const tipologia = ref('')
const radioMetros = ref(500)
const etapaActual = ref(1)
const etapasRuta = ref<Fila[]>([])
const filas = ref<Fila[]>([])
const cargando = ref(false)
const consultado = ref(false)

const columnas: Columna[] = [
  { clave: 'codigoservicio', titulo: 'Código' },
  { clave: 'nombreservicio', titulo: 'Servicio' },
  { clave: 'tipologia', titulo: 'Tipología' },
  { clave: 'precio', titulo: 'Precio', tipo: 'dinero' },
  { clave: 'tipooferente', titulo: 'Tipo oferente' },
  { clave: 'oferente', titulo: 'Oferente' },
  { clave: 'etapamascercana', titulo: 'Etapa cercana', tipo: 'numero' },
  { clave: 'tipoetapa', titulo: 'Tipo etapa' },
  { clave: 'puntoreferencia', titulo: 'Punto de referencia' },
  { clave: 'distanciametros', titulo: 'Distancia (m)', tipo: 'numero' },
  { clave: 'tiempollegadamin', titulo: 'Llegada (min)', tipo: 'numero' },
  { clave: 'tiempoacumuladorutamin', titulo: 'Acum. ruta (min)', tipo: 'numero' },
]

watch(
  () => props.rutaInicial,
  (ini) => {
    if (ini) {
      rutaSel.value = `${ini.estado}|${ini.municipio}|${ini.ruta}`
      etapaActual.value = 1
      cargarEtapasYConsultar()
    }
  },
  { immediate: true },
)

watch(
  () => props.rutas,
  (lista) => {
    if (!rutaSel.value && lista.length) {
      rutaSel.value = claveRuta(lista[0]!)
      cargarEtapasYConsultar()
    }
  },
  { immediate: true },
)

const precioPromedio = computed(() => {
  if (!filas.value.length) return 0
  return filas.value.reduce((a, f) => a + Number(f.precio ?? 0), 0) / filas.value.length
})

const distanciaMinima = computed(() => {
  if (!filas.value.length) return 0
  return Math.min(...filas.value.map((f) => Number(f.distanciametros ?? 0)))
})

const tipologiasEncontradas = computed(() => new Set(filas.value.map((f) => String(f.tipologia ?? ''))).size)

async function cargarEtapas() {
  const clave = parseClaveRuta(rutaSel.value)
  if (!clave) {
    etapasRuta.value = []
    return
  }
  try {
    etapasRuta.value = (await http.get('/b/rutas/etapas', { params: clave })).data
    if (etapaActual.value > etapasRuta.value.length || etapaActual.value < 1) {
      etapaActual.value = 1
    }
  } catch {
    etapasRuta.value = []
  }
}

async function cargarEtapasYConsultar() {
  await cargarEtapas()
  await consultar()
}

async function consultar() {
  const clave = parseClaveRuta(rutaSel.value)
  if (!clave) return
  cargando.value = true
  try {
    const params: Record<string, string | number> = {
      estado: clave.estado,
      municipio: clave.municipio,
      ruta: clave.ruta,
      radioMetros: Math.max(50, Number(radioMetros.value) || 500),
      etapaActual: Math.max(1, Number(etapaActual.value) || 1),
    }
    if (tipologia.value) params.tipologia = tipologia.value
    filas.value = (await http.get('/b/consultas/con-03', { params })).data
    consultado.value = true
  } catch (e) {
    avisar(mensajeError(e), 'error')
    filas.value = []
  } finally {
    cargando.value = false
  }
}
</script>

<template>
  <div class="pila">
    <section class="tarjeta">
      <div class="tarjeta-cab">
        <div>
          <h2><span class="pastilla-rep">CON-03</span> Servicios disponibles a lo largo de una ruta (M-11)</h2>
          <small>Calcula cercanía geográfica mediante Haversine (SQL puro) desde la etapa actual hacia cada servicio y estima el tiempo de llegada.</small>
        </div>
      </div>

      <form class="filtros-grid" @submit.prevent="consultar">
        <div class="campo ruta-campo">
          <label>Ruta <span class="req">*</span></label>
          <select v-model="rutaSel" required @change="cargarEtapasYConsultar">
            <option value="" disabled>Selecciona una ruta…</option>
            <option v-for="r in rutas" :key="claveRuta(r)" :value="claveRuta(r)">
              {{ r.nombreruta }} · {{ r.nombremunicipio }}, {{ r.nombreestado }} ({{ r.tiporuta }})
            </option>
          </select>
        </div>

        <div class="campo">
          <label>Tipología de servicio</label>
          <select v-model="tipologia">
            <option value="">Todas las tipologías</option>
            <option v-for="t in catalogos?.tipologiasServicio ?? []" :key="t" :value="t">{{ t }}</option>
          </select>
        </div>

        <div class="campo">
          <label>Radio Haversine (m)</label>
          <input v-model.number="radioMetros" type="number" min="50" max="50000" step="50" />
          <div class="fila presets">
            <button v-for="r in [250, 500, 1000, 2000]" :key="r" type="button"
                    class="chip borde btn-preset" :class="{ azul: radioMetros === r }"
                    @click="radioMetros = r; consultar()">
              {{ r }} m
            </button>
          </div>
        </div>

        <div class="campo">
          <label>Desde etapa actual</label>
          <select v-model.number="etapaActual">
            <option v-if="!etapasRuta.length" :value="1">Etapa 1 (inicio)</option>
            <option v-for="e in etapasRuta" :key="Number(e.numeroorden)" :value="Number(e.numeroorden)">
              #{{ e.numeroorden }} · {{ e.nombrepunto }} ({{ e.tipopunto }})
            </option>
          </select>
        </div>

        <div class="fila botones">
          <button type="submit" class="boton" :disabled="cargando || !rutaSel">
            <Icono nombre="buscar" :tam="15" />{{ cargando ? 'Buscando…' : 'Buscar servicios' }}
          </button>
        </div>
      </form>
    </section>

    <section v-if="consultado" class="kpis">
      <Kpi icono="servicios" tono="azul" :valor="numero(filas.length)" etiqueta="Servicios en radio" />
      <Kpi icono="ubicacion" tono="verde" :valor="filas.length ? `${numero(distanciaMinima, 0)} m` : '—'" etiqueta="Servicio más cercano" />
      <Kpi icono="dinero" tono="oro" :valor="filas.length ? dinero(precioPromedio) : '—'" etiqueta="Precio promedio" />
      <Kpi icono="tag" tono="morado" :valor="numero(tipologiasEncontradas)" etiqueta="Tipologías halladas" />
    </section>

    <section class="tarjeta">
      <p v-if="cargando" class="cargando">Calculando servicios cercanos con fórmula de Haversine…</p>
      <TablaDatos v-else :filas="filas" :columnas="columnas" titulo="CON-03_servicios_en_ruta" />
    </section>
  </div>
</template>

<style scoped>
.filtros-grid { display: grid; grid-template-columns: 1.5fr 1fr 1fr 1.1fr auto; gap: 12px; align-items: start; }
.botones { padding-top: 22px; }
.presets { gap: 4px; flex-wrap: wrap; margin-top: 2px; }
.btn-preset { cursor: pointer; font-size: 11px; padding: 1px 7px; }
@media (max-width: 1100px) { .filtros-grid { grid-template-columns: 1fr 1fr; } .ruta-campo { grid-column: 1 / -1; } .botones { padding-top: 0; } }
@media (max-width: 620px) { .filtros-grid { grid-template-columns: 1fr; } }
</style>
