<script setup lang="ts">
// Plantilla común de los reportes del módulo A (REP-A-01 a REP-A-05) · Autoría: Stephany Trias
// Lee la vista del reporte desde /api/a/reportes/{codigo}, filtra por estado y municipio,
// muestra indicadores, un gráfico top 5 y la tabla con paginado, orden y búsqueda.
import { computed, onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { buscarReporte } from '@/config/reportes'
import { numero } from '@/lib/formato'
import ReporteMarco from '@/components/ReporteMarco.vue'
import TablaDatos from '@/components/TablaDatos.vue'
import Kpi from '@/components/Kpi.vue'
import BarrasHorizontales from '@/components/graficos/BarrasHorizontales.vue'
import { PRIMARIO } from '@/components/graficos/paleta'

type Fila = Record<string, any>
export interface IndicadorA { etiqueta: string; icono: string; tono: string; clave: string; modo: 'suma' | 'promedio' | 'filas' }

const props = defineProps<{
  codigo: string
  fuente: string
  /** Columna con el nombre de cada barra y columna con su valor. */
  barraEtiqueta: string
  barraValor: string
  tituloGrafico: string
  indicadores: IndicadorA[]
}>()

const reporte = buscarReporte(props.codigo)!
const datos = ref<Fila[]>([])
const borrador = reactive({ estado: '', municipio: '' })
const aplicado = reactive({ ...borrador })
const generando = ref(false)

async function generar(primera = false) {
  generando.value = true
  try {
    if (primera) datos.value = (await http.get(`/a/reportes/${props.codigo}`)).data
    Object.assign(aplicado, borrador)
  } catch (e) { avisar(mensajeError(e), 'error') } finally { generando.value = false }
}
onMounted(() => generar(true))

const estados = computed(() => [...new Set(datos.value.map((f) => f.estado).filter(Boolean))].sort())
const municipios = computed(() => [...new Set(datos.value.filter((f) => !borrador.estado || f.estado === borrador.estado)
  .map((f) => f.municipio).filter(Boolean))].sort())
const filas = computed(() => datos.value.filter((f) => (!aplicado.estado || f.estado === aplicado.estado)
  && (!aplicado.municipio || f.municipio === aplicado.municipio)))

function valorIndicador(i: IndicadorA): string {
  if (i.modo === 'filas') return numero(filas.value.length)
  const v = filas.value.filter((f) => f[i.clave] != null).map((f) => Number(f[i.clave]))
  if (!v.length) return '—'
  const s = v.reduce((a, b) => a + b, 0)
  return i.modo === 'suma' ? numero(s) : (s / v.length).toFixed(1).replace('.', ',')
}

const top = computed(() => {
  const acumulado = new Map<string, number>()
  for (const f of filas.value) {
    const k = String(f[props.barraEtiqueta] ?? '—')
    acumulado.set(k, (acumulado.get(k) ?? 0) + Number(f[props.barraValor] ?? 0))
  }
  return [...acumulado.entries()].sort((a, b) => b[1] - a[1]).slice(0, 5).map(([etiqueta, valor]) => ({ etiqueta, valor }))
})
const salida = computed(() => filas.value.map((f) => reporte.columnas.map((c) => f[c.clave] ?? '')))
</script>

<template>
  <ReporteMarco :reporte="reporte" :fuente="fuente" :generando="generando" @generar="generar()"
                :filtros="{ Estado: aplicado.estado, Municipio: aplicado.municipio }"
                :columnas="reporte.columnas.map((c) => c.titulo)" :filas="salida">
    <template #filtros>
      <div class="campo"><label>Estado</label>
        <select v-model="borrador.estado" @change="borrador.municipio = ''"><option value="">Todos</option><option v-for="e in estados" :key="e">{{ e }}</option></select></div>
      <div class="campo"><label>Municipio</label>
        <select v-model="borrador.municipio"><option value="">Todos</option><option v-for="m in municipios" :key="m">{{ m }}</option></select></div>
    </template>
    <template #kpis>
      <Kpi v-for="i in indicadores" :key="i.etiqueta" :icono="i.icono" :tono="i.tono" :valor="valorIndicador(i)" :etiqueta="i.etiqueta" />
    </template>
    <template #grafico>
      <section class="tarjeta">
        <h2>{{ tituloGrafico }}</h2>
        <small class="sub">Top 5{{ aplicado.estado ? ` en ${aplicado.estado}` : '' }}.</small>
        <BarrasHorizontales class="mt" :items="top" :color="PRIMARIO" :ancho-etiqueta="150" />
        <p v-if="!top.length" class="tenue peq">Sin datos para esos filtros.</p>
      </section>
    </template>
    <template #tabla>
      <h2>Datos de salida</h2>
      <small class="sub">Fuente: {{ fuente }} (06b_reportes.sql).</small>
      <TablaDatos class="mt" :filas="filas" :columnas="reporte.columnas" />
    </template>
  </ReporteMarco>
</template>

<style scoped>
.mt { margin-top: 12px; }
</style>
