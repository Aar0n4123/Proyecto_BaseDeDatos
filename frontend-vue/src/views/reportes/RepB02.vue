<script setup lang="ts">
// M-48 · REP-B-02 Transitabilidad y tramos con mayor frecuencia de cierre · Autoría: Aaron Rojas
// Fuente: v_rep_b02_transitabilidad_tramos (06b_reportes.sql). Roles: admin, institución, funcionario, guía.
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
import { PRIMARIO } from '@/components/graficos/paleta'

interface FilaRepB02 extends Record<string, unknown> {
  codigovia: string
  nombrevia: string
  tipovia: string
  numerotramo: number
  longitud: number
  desnivel: number
  trazado: string
  condicionterreno: string
  estadooperativo: string
  modospermitidos: string | null
  incidenciashistoricas: number
  incidenciasvalidadas: number
  incidenciaspreliminares: number
  incidenciasactivas: number
  incidenciasresueltas: number
  incidenciascriticas: number
  duracionacumuladacierreshoras: number
  duracionacumuladacierresdias: number
  cantidadrutasafectadas: number
  estadosafectados: string | null
  rutasafectadas: string | null
}

const reporte = buscarReporte('rep-b-02')!
const datos = ref<FilaRepB02[]>([])
const borrador = reactive({ estadoOperativo: '', trazado: '', estadoAfectado: '', modo: '', alcance: 'todos' })
const aplicado = reactive({ ...borrador })
const metricaTop = ref<'horas' | 'incidencias'>('horas')
const generando = ref(false)

function aNum(v: unknown): number {
  const n = Number(v ?? 0)
  return Number.isFinite(n) ? n : 0
}

function normalizar(raw: Record<string, unknown>[]): FilaRepB02[] {
  return raw.map((r) => ({
    codigovia: String(r.codigovia ?? ''),
    nombrevia: String(r.nombrevia ?? ''),
    tipovia: String(r.tipovia ?? ''),
    numerotramo: aNum(r.numerotramo),
    longitud: aNum(r.longitud),
    desnivel: aNum(r.desnivel),
    trazado: String(r.trazado ?? ''),
    condicionterreno: String(r.condicionterreno ?? ''),
    estadooperativo: String(r.estadooperativo ?? ''),
    modospermitidos: r.modospermitidos ? String(r.modospermitidos) : null,
    incidenciashistoricas: aNum(r.incidenciashistoricas),
    incidenciasvalidadas: aNum(r.incidenciasvalidadas),
    incidenciaspreliminares: aNum(r.incidenciaspreliminares),
    incidenciasactivas: aNum(r.incidenciasactivas),
    incidenciasresueltas: aNum(r.incidenciasresueltas),
    incidenciascriticas: aNum(r.incidenciascriticas),
    duracionacumuladacierreshoras: aNum(r.duracionacumuladacierreshoras),
    duracionacumuladacierresdias: aNum(r.duracionacumuladacierresdias),
    cantidadrutasafectadas: aNum(r.cantidadrutasafectadas),
    estadosafectados: r.estadosafectados ? String(r.estadosafectados) : null,
    rutasafectadas: r.rutasafectadas ? String(r.rutasafectadas) : null,
  }))
}

async function generar() {
  generando.value = true
  try {
    const resp = await http.get('/b/reportes/rep-b-02')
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

const trazados = computed(() => [...new Set(datos.value.map((f) => f.trazado).filter(Boolean))].sort((a, b) => a.localeCompare(b, 'es')))
const estadosAfectados = computed(() =>
  [...new Set(datos.value.flatMap((f) => partes(f.estadosafectados)))].sort((a, b) => a.localeCompare(b, 'es')),
)
const modos = computed(() =>
  [...new Set(datos.value.flatMap((f) => partes(f.modospermitidos)))].sort((a, b) => a.localeCompare(b, 'es')),
)

const filas = computed(() =>
  datos.value.filter((f) => {
    if (aplicado.estadoOperativo && f.estadooperativo !== aplicado.estadoOperativo) return false
    if (aplicado.trazado && f.trazado !== aplicado.trazado) return false
    if (aplicado.estadoAfectado && !partes(f.estadosafectados).includes(aplicado.estadoAfectado)) return false
    if (aplicado.modo && !partes(f.modospermitidos).includes(aplicado.modo)) return false
    if (aplicado.alcance === 'con_incidencias' && f.incidenciashistoricas <= 0) return false
    if (aplicado.alcance === 'con_cierre' && f.estadooperativo === 'habilitado') return false
    return true
  }),
)

const tot = computed(() => {
  const tramos = filas.value.length
  const conCierre = filas.value.filter((f) => f.estadooperativo !== 'habilitado').length
  const cierreTotal = filas.value.filter((f) => f.estadooperativo === 'cierre total').length
  const historicas = filas.value.reduce((s, f) => s + f.incidenciashistoricas, 0)
  const activas = filas.value.reduce((s, f) => s + f.incidenciasactivas, 0)
  const criticas = filas.value.reduce((s, f) => s + f.incidenciascriticas, 0)
  const horas = filas.value.reduce((s, f) => s + f.duracionacumuladacierreshoras, 0)
  const rutasUnicas = new Set(filas.value.flatMap((f) => partes(f.rutasafectadas, ';'))).size
  return { tramos, conCierre, cierreTotal, historicas, activas, criticas, horas, dias: horas / 24, rutasUnicas }
})

const donaEstados = computed(() => {
  const hab = filas.value.filter((f) => f.estadooperativo === 'habilitado').length
  const parc = filas.value.filter((f) => f.estadooperativo === 'cierre parcial').length
  const totC = filas.value.filter((f) => f.estadooperativo === 'cierre total').length
  return [
    { etiqueta: 'Habilitado', valor: hab, color: '#15936b' },
    { etiqueta: 'Cierre parcial', valor: parc, color: '#d99a00' },
    { etiqueta: 'Cierre total', valor: totC, color: '#c0262d' },
  ].filter((x) => x.valor > 0)
})

const topTramos = computed(() => {
  const ordenados = [...filas.value].sort((a, b) =>
    metricaTop.value === 'horas'
      ? b.duracionacumuladacierreshoras - a.duracionacumuladacierreshoras || b.incidenciashistoricas - a.incidenciashistoricas
      : b.incidenciashistoricas - a.incidenciashistoricas || b.duracionacumuladacierreshoras - a.duracionacumuladacierreshoras,
  )
  return ordenados
    .filter((f) => (metricaTop.value === 'horas' ? f.duracionacumuladacierreshoras > 0 : f.incidenciashistoricas > 0))
    .slice(0, 6)
    .map((f) => ({
      etiqueta: `${f.codigovia} T${f.numerotramo} · ${f.nombrevia}`,
      valor: metricaTop.value === 'horas' ? f.duracionacumuladacierreshoras : f.incidenciashistoricas,
      detalle: f.estadooperativo,
    }))
})

const etiquetaAlcance: Record<string, string> = {
  todos: 'Todos los tramos',
  con_incidencias: 'Solo con historial de incidencias',
  con_cierre: 'Solo en cierre parcial o total',
}

const columnasExport = computed(() => reporte.columnas.map((c) => c.titulo))
const filasExport = computed(() =>
  filas.value.map((f) => [
    f.codigovia,
    f.nombrevia,
    f.numerotramo,
    f.trazado,
    f.condicionterreno,
    f.estadooperativo,
    f.modospermitidos ?? '',
    f.incidenciashistoricas,
    f.incidenciasactivas,
    f.incidenciascriticas,
    f.duracionacumuladacierreshoras.toFixed(2),
    f.duracionacumuladacierresdias.toFixed(2),
    f.cantidadrutasafectadas,
    f.rutasafectadas ?? '',
  ]),
)
</script>

<template>
  <ReporteMarco
    :reporte="reporte"
    fuente="v_rep_b02_transitabilidad_tramos"
    :generando="generando"
    @generar="generar"
    :filtros="{
      'Estado operativo': aplicado.estadoOperativo,
      Trazado: aplicado.trazado,
      'Estado afectado': aplicado.estadoAfectado,
      Modo: aplicado.modo,
      Alcance: etiquetaAlcance[aplicado.alcance] ?? '',
    }"
    :columnas="columnasExport"
    :filas="filasExport"
  >
    <template #filtros>
      <div class="campo">
        <label>Estado operativo</label>
        <select v-model="borrador.estadoOperativo">
          <option value="">Todos</option>
          <option value="habilitado">Habilitado</option>
          <option value="cierre parcial">Cierre parcial</option>
          <option value="cierre total">Cierre total</option>
        </select>
      </div>
      <div class="campo">
        <label>Trazado</label>
        <select v-model="borrador.trazado">
          <option value="">Todos</option>
          <option v-for="t in trazados" :key="t" :value="t">{{ capital(t) }}</option>
        </select>
      </div>
      <div class="campo">
        <label>Estado afectado</label>
        <select v-model="borrador.estadoAfectado">
          <option value="">Todos</option>
          <option v-for="e in estadosAfectados" :key="e" :value="e">{{ e }}</option>
        </select>
      </div>
      <div class="campo">
        <label>Modo permitido</label>
        <select v-model="borrador.modo">
          <option value="">Todos</option>
          <option v-for="m in modos" :key="m" :value="m">{{ capital(m) }}</option>
        </select>
      </div>
      <div class="campo">
        <label>Alcance</label>
        <select v-model="borrador.alcance">
          <option value="todos">Todos los tramos</option>
          <option value="con_incidencias">Con historial de incidencias</option>
          <option value="con_cierre">Con cierre parcial o total</option>
        </select>
      </div>
    </template>

    <template #kpis>
      <Kpi icono="tramo" tono="azul" :valor="numero(tot.tramos)" etiqueta="Tramos analizados"
           :chip="`${numero(tot.conCierre)} con cierre`" :chip-tono="tot.cierreTotal > 0 ? 'rojo' : 'naranja'" />
      <Kpi icono="incidencia" tono="naranja" :valor="numero(tot.historicas)" etiqueta="Incidencias históricas"
           :chip="`${numero(tot.activas)} activas`" chip-tono="naranja" />
      <Kpi icono="reloj" tono="rojo" :valor="`${numero(tot.horas, 1)} h`" etiqueta="Duración acumulada de cierres"
           :chip="`${numero(tot.dias, 1)} días`" chip-tono="rojo" />
      <Kpi icono="ruta" tono="morado" :valor="numero(tot.rutasUnicas)" etiqueta="Rutas vinculadas a tramos"
           :chip="`${numero(tot.criticas)} inc. críticas`" chip-tono="morado" />
    </template>

    <template #grafico>
      <section class="tarjeta">
        <h2>Distribución de transitabilidad</h2>
        <small class="sub">Estado operativo actual de los tramos incluidos en el filtro.</small>
        <Dona v-if="donaEstados.length" class="mt" :items="donaEstados" :centro="numero(tot.tramos)" subcentro="tramos" />
        <p v-else class="vacio">Sin tramos para graficar.</p>
      </section>

      <section class="tarjeta">
        <div class="fila entre envolver">
          <div>
            <h2>Tramos más impactados</h2>
            <small class="sub">Top 6 según la métrica seleccionada.</small>
          </div>
          <div class="segmento no-imprimir">
            <button type="button" :class="{ activo: metricaTop === 'horas' }" @click="metricaTop = 'horas'">Horas cierre</button>
            <button type="button" :class="{ activo: metricaTop === 'incidencias' }" @click="metricaTop = 'incidencias'">Incidencias</button>
          </div>
        </div>
        <BarrasHorizontales
          class="mt"
          :items="topTramos"
          :color="metricaTop === 'horas' ? '#c0262d' : PRIMARIO"
          :ancho-etiqueta="170"
          :formato="metricaTop === 'horas' ? (n) => `${numero(n, 1)} h` : undefined"
        />
        <p class="aviso info peq mt">
          <Icono nombre="info" :tam="15" />
          <span>
            Duración acumulada calculada sobre incidencias validadas en <code>GESTIONA</code>:
            en resueltas se suma <code>FechaHoraCierre − FechaHoraValidacion</code>; en activas, <code>CURRENT_TIMESTAMP − FechaHoraValidacion</code>.
          </span>
        </p>
      </section>
    </template>

    <template #tabla>
      <h2>Datos de salida · transitabilidad y cierres por tramo</h2>
      <small class="sub">Filas resaltadas corresponden a cierre total o presencia de incidencias activas.</small>
      <div class="mt">
        <TablaDatos
          :filas="filas"
          :columnas="reporte.columnas"
          titulo="REP-B-02 Transitabilidad de tramos"
          :por-pagina="10"
          :resaltar="(f) => f.estadooperativo === 'cierre total' || Number(f.incidenciasactivas ?? 0) > 0"
        />
      </div>
    </template>
  </ReporteMarco>
</template>

<style scoped>
.mt { margin-top: 12px; }
</style>
