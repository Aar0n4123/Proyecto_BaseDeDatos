<script setup lang="ts">
// M-49 · REP-B-03 Estado operacional de paradas y transbordos · Autoría: Aaron Rojas
// Fuente: v_rep_b03_estado_paradas (06b_reportes.sql). Roles: admin, institución, funcionario, guía.
import { computed, onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { buscarReporte } from '@/config/reportes'
import { capital, numero } from '@/lib/formato'
import ReporteMarco from '@/components/ReporteMarco.vue'
import TablaDatos from '@/components/TablaDatos.vue'
import Kpi from '@/components/Kpi.vue'
import Icono from '@/components/Icono.vue'
import Dona from '@/components/graficos/Dona.vue'
import BarrasHorizontales from '@/components/graficos/BarrasHorizontales.vue'
import { CATEGORICA, PRIMARIO } from '@/components/graficos/paleta'

interface FilaRepB03 extends Record<string, unknown> {
  codigoparada: string
  nombre: string
  modalidad: string
  tarifabasica: number
  nivelaccesibilidad: string
  estadooperativo: string
  disponibletransbordo: boolean
  motivoafectacion: string
  equipamiento: string
  totaltramosasociados: number
  tramoshabilitados: number
  tramoscierreparcial: number
  tramoscierretotal: number
  tramosconincidenciaactiva: number
  tramosafectados: string | null
  todostramosasociados: string | null
  cantidadrutasvinculadas: number
  estadosvinculados: string | null
  rutasvinculadas: string | null
}

const reporte = buscarReporte('rep-b-03')!
const datos = ref<FilaRepB03[]>([])
const borrador = reactive({ modalidad: '', estadoOperativo: '', accesibilidad: '', transbordo: '', estadoVinculado: '' })
const aplicado = reactive({ ...borrador })
const generando = ref(false)

function aNum(v: unknown): number {
  const n = Number(v ?? 0)
  return Number.isFinite(n) ? n : 0
}

function normalizar(raw: Record<string, unknown>[]): FilaRepB03[] {
  return raw.map((r) => ({
    codigoparada: String(r.codigoparada ?? ''),
    nombre: String(r.nombre ?? ''),
    modalidad: String(r.modalidad ?? ''),
    tarifabasica: aNum(r.tarifabasica),
    nivelaccesibilidad: String(r.nivelaccesibilidad ?? ''),
    estadooperativo: String(r.estadooperativo ?? ''),
    disponibletransbordo: Boolean(r.disponibletransbordo),
    motivoafectacion: String(r.motivoafectacion ?? ''),
    equipamiento: String(r.equipamiento ?? 'Sin equipamiento'),
    totaltramosasociados: aNum(r.totaltramosasociados),
    tramoshabilitados: aNum(r.tramoshabilitados),
    tramoscierreparcial: aNum(r.tramoscierreparcial),
    tramoscierretotal: aNum(r.tramoscierretotal),
    tramosconincidenciaactiva: aNum(r.tramosconincidenciaactiva),
    tramosafectados: r.tramosafectados ? String(r.tramosafectados) : null,
    todostramosasociados: r.todostramosasociados ? String(r.todostramosasociados) : null,
    cantidadrutasvinculadas: aNum(r.cantidadrutasvinculadas),
    estadosvinculados: r.estadosvinculados ? String(r.estadosvinculados) : null,
    rutasvinculadas: r.rutasvinculadas ? String(r.rutasvinculadas) : null,
  }))
}

async function generar() {
  generando.value = true
  try {
    const resp = await http.get('/b/reportes/rep-b-03')
    datos.value = normalizar((resp.data ?? []) as Record<string, unknown>[])
    Object.assign(aplicado, borrador)
  } catch (e) {
    avisar(mensajeError(e), 'error')
  } finally {
    generando.value = false
  }
}

onMounted(generar)

const partes = (s: string | null | undefined, sep = ',') =>
  String(s ?? '')
    .split(sep)
    .map((x) => x.trim())
    .filter(Boolean)

const modalidades = computed(() => [...new Set(datos.value.map((f) => f.modalidad).filter(Boolean))].sort((a, b) => a.localeCompare(b, 'es')))
const estadosOp = computed(() => [...new Set(datos.value.map((f) => f.estadooperativo).filter(Boolean))].sort((a, b) => a.localeCompare(b, 'es')))
const accesibilidades = computed(() => [...new Set(datos.value.map((f) => f.nivelaccesibilidad).filter(Boolean))].sort((a, b) => a.localeCompare(b, 'es')))
const estadosVinculados = computed(() =>
  [...new Set(datos.value.flatMap((f) => partes(f.estadosvinculados)))].sort((a, b) => a.localeCompare(b, 'es')),
)

const filas = computed(() =>
  datos.value.filter((f) => {
    if (aplicado.modalidad && f.modalidad !== aplicado.modalidad) return false
    if (aplicado.estadoOperativo && f.estadooperativo !== aplicado.estadoOperativo) return false
    if (aplicado.accesibilidad && f.nivelaccesibilidad !== aplicado.accesibilidad) return false
    if (aplicado.transbordo === 'si' && !f.disponibletransbordo) return false
    if (aplicado.transbordo === 'no' && f.disponibletransbordo) return false
    if (aplicado.estadoVinculado && !partes(f.estadosvinculados).includes(aplicado.estadoVinculado)) return false
    return true
  }),
)

const tot = computed(() => {
  const total = filas.value.length
  const sinTransbordo = filas.value.filter((f) => !f.disponibletransbordo).length
  const fueraServicio = filas.value.filter((f) => f.estadooperativo === 'fuera de servicio').length
  const mantenimiento = filas.value.filter((f) => f.estadooperativo === 'en mantenimiento').length
  const tramosCierreTotal = filas.value.reduce((s, f) => s + f.tramoscierretotal, 0)
  const tramosConInc = filas.value.reduce((s, f) => s + f.tramosconincidenciaactiva, 0)
  const rutasUnicas = new Set(filas.value.flatMap((f) => partes(f.rutasvinculadas, ';'))).size
  return { total, sinTransbordo, fueraServicio, mantenimiento, tramosCierreTotal, tramosConInc, rutasUnicas }
})

const pctSinTransbordo = computed(() =>
  tot.value.total ? `${((tot.value.sinTransbordo / tot.value.total) * 100).toFixed(1).replace('.', ',')} %` : '0 %',
)

const COLOR_MOTIVO: Record<string, string> = {
  'parada fuera de servicio': '#c0262d',
  'parada en mantenimiento': '#d99a00',
  'tramo adyacente con cierre total': '#9b6cf0',
  'vía adyacente con cierre parcial o incidencia activa': '#2948a8',
}

const donaMotivos = computed(() => {
  const m = new Map<string, number>()
  for (const f of filas.value) {
    m.set(f.motivoafectacion, (m.get(f.motivoafectacion) ?? 0) + 1)
  }
  return [...m.entries()]
    .sort((a, b) => b[1] - a[1])
    .map(([etiqueta, valor], i) => ({
      etiqueta,
      valor,
      color: COLOR_MOTIVO[etiqueta] ?? CATEGORICA[i % CATEGORICA.length]!,
    }))
})

const porModalidad = computed(() => {
  const m = new Map<string, number>()
  for (const f of filas.value) {
    m.set(f.modalidad, (m.get(f.modalidad) ?? 0) + 1)
  }
  return [...m.entries()]
    .map(([etiqueta, valor]) => ({ etiqueta: capital(etiqueta), valor }))
    .sort((a, b) => b.valor - a.valor)
})

const columnasExport = computed(() => reporte.columnas.map((c) => c.titulo))
const filasExport = computed(() =>
  filas.value.map((f) => [
    f.codigoparada,
    f.nombre,
    f.modalidad,
    f.tarifabasica.toFixed(2),
    f.nivelaccesibilidad,
    f.estadooperativo,
    f.disponibletransbordo ? 'Sí' : 'No',
    f.motivoafectacion,
    f.equipamiento,
    f.tramoscierretotal,
    f.tramoscierreparcial,
    f.tramosconincidenciaactiva,
    f.tramosafectados ?? '',
    f.cantidadrutasvinculadas,
  ]),
)
</script>

<template>
  <ReporteMarco
    :reporte="reporte"
    fuente="v_rep_b03_estado_paradas"
    :generando="generando"
    @generar="generar"
    :filtros="{
      Modalidad: aplicado.modalidad,
      'Estado operativo': aplicado.estadoOperativo,
      Accesibilidad: aplicado.accesibilidad,
      Transbordo: aplicado.transbordo === 'si' ? 'Disponible' : aplicado.transbordo === 'no' ? 'No disponible' : '',
      Estado: aplicado.estadoVinculado,
    }"
    :columnas="columnasExport"
    :filas="filasExport"
  >
    <template #filtros>
      <div class="campo">
        <label>Modalidad</label>
        <select v-model="borrador.modalidad">
          <option value="">Todas</option>
          <option v-for="m in modalidades" :key="m" :value="m">{{ capital(m) }}</option>
        </select>
      </div>
      <div class="campo">
        <label>Estado operativo</label>
        <select v-model="borrador.estadoOperativo">
          <option value="">Todos</option>
          <option v-for="e in estadosOp" :key="e" :value="e">{{ capital(e) }}</option>
        </select>
      </div>
      <div class="campo">
        <label>Accesibilidad</label>
        <select v-model="borrador.accesibilidad">
          <option value="">Todas</option>
          <option v-for="a in accesibilidades" :key="a" :value="a">{{ capital(a) }}</option>
        </select>
      </div>
      <div class="campo">
        <label>Transbordo</label>
        <select v-model="borrador.transbordo">
          <option value="">Todos</option>
          <option value="no">No disponible</option>
          <option value="si">Disponible (con alerta)</option>
        </select>
      </div>
      <div class="campo">
        <label>Estado vinculado</label>
        <select v-model="borrador.estadoVinculado">
          <option value="">Todos</option>
          <option v-for="e in estadosVinculados" :key="e" :value="e">{{ e }}</option>
        </select>
      </div>
    </template>

    <template #kpis>
      <Kpi icono="bus" tono="azul" :valor="numero(tot.total)" etiqueta="Paradas con afectación"
           :chip="`${numero(tot.tramosConInc)} tramos con inc.`" chip-tono="azul" />
      <Kpi icono="x" tono="rojo" :valor="numero(tot.sinTransbordo)" etiqueta="Sin transbordo disponible"
           :chip="pctSinTransbordo" chip-tono="rojo" />
      <Kpi icono="incidencia" tono="naranja" :valor="numero(tot.fueraServicio + tot.mantenimiento)" etiqueta="Fuera de servicio / Mant."
           :chip="`${tot.fueraServicio} fuera · ${tot.mantenimiento} mant.`" chip-tono="naranja" />
      <Kpi icono="ruta" tono="morado" :valor="numero(tot.rutasUnicas)" etiqueta="Rutas vinculadas"
           :chip="`${numero(tot.tramosCierreTotal)} tramos cierre total`" chip-tono="morado" />
    </template>

    <template #grafico>
      <section class="tarjeta">
        <h2>Motivo de afectación</h2>
        <small class="sub">Causas por las que la parada figura en alerta operacional o sin transbordo.</small>
        <Dona v-if="donaMotivos.length" class="mt" :items="donaMotivos" :centro="numero(tot.total)" subcentro="paradas" />
        <p v-else class="vacio">Todas las paradas se encuentran operativas sin alertas para estos filtros.</p>
      </section>

      <section class="tarjeta">
        <h2>Paradas afectadas por modalidad</h2>
        <small class="sub">Distribución según tipo de transporte (metro, autobús, teleférico, embarcadero).</small>
        <BarrasHorizontales class="mt" :items="porModalidad" :color="PRIMARIO" :ancho-etiqueta="155" />
        <p class="aviso info peq mt">
          <Icono nombre="info" :tam="15" />
          <span>
            Regla <code>RE-24</code> / <code>RR-B-14</code>: <code>DisponibleTransbordo</code> es derivado y se vuelve falso cuando la parada no está
            activa o al menos uno de sus tramos asociados presenta <code>cierre total</code>.
          </span>
        </p>
      </section>
    </template>

    <template #tabla>
      <h2>Datos de salida · paradas con novedad operacional</h2>
      <small class="sub">Filas resaltadas indican paradas sin transbordo disponible o fuera de servicio.</small>
      <div class="mt">
        <TablaDatos
          :filas="filas"
          :columnas="reporte.columnas"
          titulo="REP-B-03 Estado operacional de paradas"
          :por-pagina="10"
          :resaltar="(f) => !f.disponibletransbordo || f.estadooperativo === 'fuera de servicio'"
        />
      </div>
    </template>
  </ReporteMarco>
</template>

<style scoped>
.mt { margin-top: 12px; }
</style>
