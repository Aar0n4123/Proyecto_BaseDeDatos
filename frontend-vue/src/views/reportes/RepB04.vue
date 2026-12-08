<script setup lang="ts">
// M-50 · REP-B-04 Demanda y uso de rutas por categoría y dificultad · Autoría: Aaron Rojas
// Fuente: v_rep_b04_demanda_rutas (06b_reportes.sql). Roles: admin, institución, funcionario, guía.
import { computed, onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { buscarReporte } from '@/config/reportes'
import { capital, numero } from '@/lib/formato'
import ReporteMarco from '@/components/ReporteMarco.vue'
import TablaDatos from '@/components/TablaDatos.vue'
import Kpi from '@/components/Kpi.vue'
import Icono from '@/components/Icono.vue'
import BarrasHorizontales from '@/components/graficos/BarrasHorizontales.vue'
import BarrasVerticales from '@/components/graficos/BarrasVerticales.vue'
import { ESTATUS, PRIMARIO } from '@/components/graficos/paleta'

interface FilaRepB04 extends Record<string, unknown> {
  estado: string
  municipio: string
  categoria: string
  nombreruta: string
  tiporuta: string
  niveldificultad: string
  mejorhorarioinicio: string | null
  duracionestimada: number
  distanciatotalmetros: number
  costobaseparadas: number
  totaletapas: number
  totalhitos: number
  totalparadas: number
  recorridostotales: number
  recorridoscompletados: number
  recorridosencurso: number
  recorridosabandonados: number
  porcentajefinalizacion: number | null
  totalevaluaciones: number
  calificacionpromedio: number | null
  seguridadpromedio: number | null
}

const reporte = buscarReporte('rep-b-04')!
const datos = ref<FilaRepB04[]>([])
const borrador = reactive({ estado: '', municipio: '', categoria: '', tipoRuta: '', dificultad: '' })
const aplicado = reactive({ ...borrador })
const generando = ref(false)

function aNum(v: unknown): number {
  const n = Number(v ?? 0)
  return Number.isFinite(n) ? n : 0
}

function aNumONull(v: unknown): number | null {
  if (v === null || v === undefined || v === '') return null
  const n = Number(v)
  return Number.isFinite(n) ? n : null
}

function normalizar(raw: Record<string, unknown>[]): FilaRepB04[] {
  return raw.map((r) => ({
    estado: String(r.estado ?? ''),
    municipio: String(r.municipio ?? ''),
    categoria: String(r.categoria ?? ''),
    nombreruta: String(r.nombreruta ?? ''),
    tiporuta: String(r.tiporuta ?? ''),
    niveldificultad: String(r.niveldificultad ?? ''),
    mejorhorarioinicio: r.mejorhorarioinicio ? String(r.mejorhorarioinicio) : null,
    duracionestimada: aNum(r.duracionestimada),
    distanciatotalmetros: aNum(r.distanciatotalmetros),
    costobaseparadas: aNum(r.costobaseparadas),
    totaletapas: aNum(r.totaletapas),
    totalhitos: aNum(r.totalhitos),
    totalparadas: aNum(r.totalparadas),
    recorridostotales: aNum(r.recorridostotales),
    recorridoscompletados: aNum(r.recorridoscompletados),
    recorridosencurso: aNum(r.recorridosencurso),
    recorridosabandonados: aNum(r.recorridosabandonados),
    porcentajefinalizacion: aNumONull(r.porcentajefinalizacion),
    totalevaluaciones: aNum(r.totalevaluaciones),
    calificacionpromedio: aNumONull(r.calificacionpromedio),
    seguridadpromedio: aNumONull(r.seguridadpromedio),
  }))
}

async function generar() {
  generando.value = true
  try {
    const resp = await http.get('/b/reportes/rep-b-04')
    datos.value = normalizar((resp.data ?? []) as Record<string, unknown>[])
    Object.assign(aplicado, borrador)
  } catch (e) {
    avisar(mensajeError(e), 'error')
  } finally {
    generando.value = false
  }
}

onMounted(generar)

const estados = computed(() => [...new Set(datos.value.map((f) => f.estado).filter(Boolean))].sort((a, b) => a.localeCompare(b, 'es')))
const municipios = computed(() =>
  [...new Set(datos.value.filter((f) => !borrador.estado || f.estado === borrador.estado).map((f) => f.municipio).filter(Boolean))]
    .sort((a, b) => a.localeCompare(b, 'es')),
)
const categorias = computed(() => [...new Set(datos.value.map((f) => f.categoria).filter(Boolean))].sort((a, b) => a.localeCompare(b, 'es')))
const tiposRuta = computed(() => [...new Set(datos.value.map((f) => f.tiporuta).filter(Boolean))].sort((a, b) => a.localeCompare(b, 'es')))

const filas = computed(() =>
  datos.value.filter(
    (f) =>
      (!aplicado.estado || f.estado === aplicado.estado) &&
      (!aplicado.municipio || f.municipio === aplicado.municipio) &&
      (!aplicado.categoria || f.categoria === aplicado.categoria) &&
      (!aplicado.tipoRuta || f.tiporuta === aplicado.tipoRuta) &&
      (!aplicado.dificultad || f.niveldificultad === aplicado.dificultad),
  ),
)

// v_rep_b04_demanda_rutas emite una fila por (ruta, categoría); deduplicamos por ruta para KPIs y dificultad sin doble conteo.
const rutasUnicas = computed(() => {
  const m = new Map<string, FilaRepB04>()
  for (const f of filas.value) {
    const clave = `${f.estado}|${f.municipio}|${f.nombreruta}`
    if (!m.has(clave)) m.set(clave, f)
  }
  return [...m.values()]
})

function promedioEvaluacion(campo: 'calificacionpromedio' | 'seguridadpromedio'): number | null {
  let num = 0
  let den = 0
  for (const r of rutasUnicas.value) {
    const v = r[campo]
    if (v !== null) {
      const peso = r.totalevaluaciones > 0 ? r.totalevaluaciones : 1
      num += v * peso
      den += peso
    }
  }
  return den > 0 ? num / den : null
}

const tot = computed(() => {
  const u = rutasUnicas.value
  const fijas = u.filter((r) => r.tiporuta.toLowerCase() === 'fija').length
  const dinamicas = u.length - fijas
  const totales = u.reduce((s, r) => s + r.recorridostotales, 0)
  const completados = u.reduce((s, r) => s + r.recorridoscompletados, 0)
  const evaluaciones = u.reduce((s, r) => s + r.totalevaluaciones, 0)
  return {
    rutas: u.length,
    fijas,
    dinamicas,
    totales,
    completados,
    pctFin: totales ? (completados / totales) * 100 : 0,
    evaluaciones,
    calif: promedioEvaluacion('calificacionpromedio'),
    seg: promedioEvaluacion('seguridadpromedio'),
  }
})

const porCategoria = computed(() => {
  const m = new Map<string, number>()
  for (const f of filas.value) {
    m.set(f.categoria, (m.get(f.categoria) ?? 0) + f.recorridoscompletados)
  }
  return [...m.entries()]
    .map(([etiqueta, valor]) => ({ etiqueta, valor }))
    .sort((a, b) => b.valor - a.valor)
    .slice(0, 6)
})

const DIFICULTADES = ['baja', 'media', 'alta'] as const
const seriesDificultad = computed(() => {
  const sumDif = (k: 'recorridoscompletados' | 'recorridosencurso' | 'recorridosabandonados') =>
    DIFICULTADES.map((d) => rutasUnicas.value.filter((r) => r.niveldificultad === d).reduce((s, r) => s + r[k], 0))
  return [
    { nombre: 'Completados', color: ESTATUS.canjeadas, valores: sumDif('recorridoscompletados') },
    { nombre: 'En curso', color: ESTATUS.pendientes, valores: sumDif('recorridosencurso') },
    { nombre: 'Abandonados', color: ESTATUS.vencidas, valores: sumDif('recorridosabandonados') },
  ]
})

const columnasExport = computed(() => reporte.columnas.map((c) => c.titulo))
const filasExport = computed(() =>
  filas.value.map((f) => [
    f.estado,
    f.municipio,
    f.categoria,
    f.nombreruta,
    f.tiporuta,
    f.niveldificultad,
    f.duracionestimada,
    f.totaletapas,
    f.totalhitos,
    f.totalparadas,
    f.recorridostotales,
    f.recorridoscompletados,
    f.porcentajefinalizacion ?? '',
    f.calificacionpromedio ?? '',
    f.seguridadpromedio ?? '',
  ]),
)
</script>

<template>
  <ReporteMarco
    :reporte="reporte"
    fuente="v_rep_b04_demanda_rutas"
    :generando="generando"
    @generar="generar"
    :filtros="{
      Estado: aplicado.estado,
      Municipio: aplicado.municipio,
      Categoría: aplicado.categoria,
      Tipo: aplicado.tipoRuta,
      Dificultad: aplicado.dificultad,
    }"
    :columnas="columnasExport"
    :filas="filasExport"
  >
    <template #filtros>
      <div class="campo">
        <label>Estado</label>
        <select v-model="borrador.estado" @change="borrador.municipio = ''">
          <option value="">Todos</option>
          <option v-for="e in estados" :key="e" :value="e">{{ e }}</option>
        </select>
      </div>
      <div class="campo">
        <label>Municipio</label>
        <select v-model="borrador.municipio">
          <option value="">Todos</option>
          <option v-for="m in municipios" :key="m" :value="m">{{ m }}</option>
        </select>
      </div>
      <div class="campo">
        <label>Categoría</label>
        <select v-model="borrador.categoria">
          <option value="">Todas</option>
          <option v-for="c in categorias" :key="c" :value="c">{{ c }}</option>
        </select>
      </div>
      <div class="campo">
        <label>Tipo de ruta</label>
        <select v-model="borrador.tipoRuta">
          <option value="">Fijas y dinámicas</option>
          <option v-for="t in tiposRuta" :key="t" :value="t">{{ t }}</option>
        </select>
      </div>
      <div class="campo">
        <label>Dificultad</label>
        <select v-model="borrador.dificultad">
          <option value="">Todas</option>
          <option value="baja">Baja</option>
          <option value="media">Media</option>
          <option value="alta">Alta</option>
        </select>
      </div>
    </template>

    <template #kpis>
      <Kpi icono="ruta" tono="azul" :valor="numero(tot.rutas)" etiqueta="Rutas únicas"
           :chip="`${tot.fijas} fijas · ${tot.dinamicas} dinám.`" chip-tono="azul" />
      <Kpi icono="recorrido" tono="verde" :valor="numero(tot.completados)" etiqueta="Recorridos completados"
           :chip="`${tot.pctFin.toFixed(1).replace('.', ',')} % de ${numero(tot.totales)}`" chip-tono="verde" />
      <Kpi icono="estrella" tono="oro" :valor="tot.calif !== null ? numero(tot.calif, 2) : '—'" etiqueta="Calificación promedio"
           :chip="`${numero(tot.evaluaciones)} eval.`" chip-tono="oro" />
      <Kpi icono="escudo" tono="cielo" :valor="tot.seg !== null ? numero(tot.seg, 2) : '—'" etiqueta="Índice de seguridad"
           chip="escala 1–5" chip-tono="cielo" />
    </template>

    <template #grafico>
      <section class="tarjeta">
        <h2>Recorridos completados por categoría</h2>
        <small class="sub">Top 6 categorías con mayor número de recorridos finalizados.</small>
        <BarrasHorizontales class="mt" :items="porCategoria" :color="PRIMARIO" :ancho-etiqueta="155" />
      </section>

      <section class="tarjeta">
        <h2>Recorridos por nivel de dificultad</h2>
        <small class="sub">Conteo sin duplicación por ruta única, desglosado por estatus del recorrido.</small>
        <BarrasVerticales class="mt" :categorias="DIFICULTADES.map(capital)" :series="seriesDificultad" :alto="225" />
        <p class="aviso info peq mt">
          <Icono nombre="info" :tam="15" />
          <span>
            La vista <code>v_rep_b04_demanda_rutas</code> emite una fila por combinación <strong>(ruta, categoría)</strong> para permitir filtros
            por temática; los KPIs y el gráfico por dificultad consolidan rutas únicas para evitar doble conteo.
          </span>
        </p>
      </section>
    </template>

    <template #tabla>
      <h2>Datos de salida · demanda y valoración por ruta y categoría</h2>
      <small class="sub">Duración estimada derivada (RE-26), desglose hitos/paradas, finalización y evaluaciones.</small>
      <div class="mt">
        <TablaDatos
          :filas="filas"
          :columnas="reporte.columnas"
          titulo="REP-B-04 Demanda y uso de rutas"
          :por-pagina="10"
          :resaltar="(f) => Number(f.recorridoscompletados ?? 0) > 0 && Number(f.calificacionpromedio ?? 0) >= 4.5"
        />
      </div>
    </template>
  </ReporteMarco>
</template>

<style scoped>
.mt { margin-top: 12px; }
</style>
