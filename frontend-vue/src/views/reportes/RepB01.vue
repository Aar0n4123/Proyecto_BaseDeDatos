<script setup lang="ts">
// M-47 · REP-B-01 Monitoreo de incidencias y tiempos de resolución por región · Autoría: Aaron Rojas
// Fuente: v_rep_b01_incidencias_region (06b_reportes.sql). Roles: admin, institución, funcionario, guía.
import { computed, onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { buscarReporte } from '@/config/reportes'
import { capital, mesCorto, mesNombre, numero } from '@/lib/formato'
import ReporteMarco from '@/components/ReporteMarco.vue'
import TablaDatos from '@/components/TablaDatos.vue'
import Kpi from '@/components/Kpi.vue'
import Icono from '@/components/Icono.vue'
import BarrasVerticales from '@/components/graficos/BarrasVerticales.vue'
import BarrasHorizontales from '@/components/graficos/BarrasHorizontales.vue'
import { PRIMARIO } from '@/components/graficos/paleta'

interface FilaRepB01 extends Record<string, unknown> {
  estado: string
  municipio: string
  parroquia: string | null
  periodo: string
  tipoobjeto: string
  estatus: string
  totalincidencias: number
  criticas: number
  medias: number
  bajas: number
  totalprorrogas: number
  incidenciasconprorroga: number
  tiempopromediovalidacionacierrehoras: number | null
  tiempopromediodeteccionacierrehoras: number | null
}

const reporte = buscarReporte('rep-b-01')!
const datos = ref<FilaRepB01[]>([])
const borrador = reactive({ estado: '', municipio: '', desde: '', hasta: '', tipoObjeto: '', estatus: '' })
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

function normalizar(raw: Record<string, unknown>[]): FilaRepB01[] {
  return raw.map((r) => ({
    estado: String(r.estado ?? 'Sin región'),
    municipio: String(r.municipio ?? 'Sin región'),
    parroquia: r.parroquia ? String(r.parroquia) : null,
    periodo: String(r.periodo ?? ''),
    tipoobjeto: String(r.tipoobjeto ?? ''),
    estatus: String(r.estatus ?? ''),
    totalincidencias: aNum(r.totalincidencias),
    criticas: aNum(r.criticas),
    medias: aNum(r.medias),
    bajas: aNum(r.bajas),
    totalprorrogas: aNum(r.totalprorrogas),
    incidenciasconprorroga: aNum(r.incidenciasconprorroga),
    tiempopromediovalidacionacierrehoras: aNumONull(r.tiempopromediovalidacionacierrehoras),
    tiempopromediodeteccionacierrehoras: aNumONull(r.tiempopromediodeteccionacierrehoras),
  }))
}

async function generar(primera = false) {
  generando.value = true
  try {
    const resp = await http.get('/b/reportes/rep-b-01')
    datos.value = normalizar((resp.data ?? []) as Record<string, unknown>[])
    if (primera && periodos.value.length) {
      borrador.desde = periodos.value[0] ?? ''
      borrador.hasta = periodos.value.at(-1) ?? ''
    }
    Object.assign(aplicado, borrador)
  } catch (e) {
    avisar(mensajeError(e), 'error')
  } finally {
    generando.value = false
  }
}

onMounted(() => generar(true))

const periodos = computed(() => [...new Set(datos.value.map((f) => f.periodo).filter(Boolean))].sort())
const estados = computed(() => [...new Set(datos.value.map((f) => f.estado))].sort((a, b) => a.localeCompare(b, 'es')))
const municipios = computed(() =>
  [...new Set(datos.value.filter((f) => !borrador.estado || f.estado === borrador.estado).map((f) => f.municipio))]
    .sort((a, b) => a.localeCompare(b, 'es')),
)

const filas = computed(() =>
  datos.value.filter(
    (f) =>
      (!aplicado.estado || f.estado === aplicado.estado) &&
      (!aplicado.municipio || f.municipio === aplicado.municipio) &&
      (!aplicado.desde || f.periodo >= aplicado.desde) &&
      (!aplicado.hasta || f.periodo <= aplicado.hasta) &&
      (!aplicado.tipoObjeto || f.tipoobjeto === aplicado.tipoObjeto) &&
      (!aplicado.estatus || f.estatus === aplicado.estatus),
  ),
)

const suma = (lista: FilaRepB01[], k: keyof FilaRepB01) => lista.reduce((s, f) => s + aNum(f[k]), 0)

function promedioPonderado(campo: 'tiempopromediovalidacionacierrehoras' | 'tiempopromediodeteccionacierrehoras'): number | null {
  let num = 0
  let den = 0
  for (const f of filas.value) {
    const val = f[campo]
    if (val !== null && f.totalincidencias > 0) {
      num += val * f.totalincidencias
      den += f.totalincidencias
    }
  }
  return den > 0 ? num / den : null
}

const tot = computed(() => ({
  incidencias: suma(filas.value, 'totalincidencias'),
  criticas: suma(filas.value, 'criticas'),
  medias: suma(filas.value, 'medias'),
  bajas: suma(filas.value, 'bajas'),
  prorrogas: suma(filas.value, 'totalprorrogas'),
  conProrroga: suma(filas.value, 'incidenciasconprorroga'),
  resueltas: suma(filas.value.filter((f) => f.estatus === 'resuelto'), 'totalincidencias'),
  promValCierre: promedioPonderado('tiempopromediovalidacionacierrehoras'),
  promDetCierre: promedioPonderado('tiempopromediodeteccionacierrehoras'),
}))

const pctCriticas = computed(() =>
  tot.value.incidencias ? `${((tot.value.criticas / tot.value.incidencias) * 100).toFixed(1).replace('.', ',')} %` : '0 %',
)

const periodosRango = computed(() =>
  periodos.value.filter((p) => (!aplicado.desde || p >= aplicado.desde) && (!aplicado.hasta || p <= aplicado.hasta)),
)

const seriesPeriodo = computed(() => {
  const porMes = (k: 'criticas' | 'medias' | 'bajas') =>
    periodosRango.value.map((p) => suma(filas.value.filter((f) => f.periodo === p), k))
  return [
    { nombre: 'Críticas', color: '#c0262d', valores: porMes('criticas') },
    { nombre: 'Medias', color: '#d99a00', valores: porMes('medias') },
    { nombre: 'Bajas', color: '#2948a8', valores: porMes('bajas') },
  ]
})

const porRegion = computed(() => {
  const m = new Map<string, number>()
  for (const f of filas.value) {
    const clave = f.estado === 'Sin región' ? 'Sin región' : `${f.municipio}, ${f.estado}`
    m.set(clave, (m.get(clave) ?? 0) + f.totalincidencias)
  }
  return [...m.entries()]
    .map(([etiqueta, valor]) => ({ etiqueta, valor }))
    .sort((a, b) => b.valor - a.valor)
    .slice(0, 6)
})

const rangoTexto = computed(() => {
  if (!aplicado.desde && !aplicado.hasta) return 'Histórico completo'
  if (aplicado.desde === aplicado.hasta) return mesNombre(aplicado.desde)
  return `${mesNombre(aplicado.desde)} a ${mesNombre(aplicado.hasta)}`
})

function horasTexto(h: number | null): string {
  if (h === null) return '—'
  if (h >= 24) return `${numero(h, 1)} h`
  return `${numero(h, 2)} h`
}

const columnasExport = computed(() => reporte.columnas.map((c) => c.titulo))
const filasExport = computed(() =>
  filas.value.map((f) => [
    f.estado,
    f.municipio,
    f.parroquia ?? 'N/A',
    f.periodo,
    capital(f.tipoobjeto),
    capital(f.estatus),
    f.totalincidencias,
    f.criticas,
    f.medias,
    f.bajas,
    f.totalprorrogas,
    f.incidenciasconprorroga,
    f.tiempopromediovalidacionacierrehoras ?? '',
    f.tiempopromediodeteccionacierrehoras ?? '',
  ]),
)
</script>

<template>
  <ReporteMarco
    :reporte="reporte"
    fuente="v_rep_b01_incidencias_region"
    :generando="generando"
    @generar="generar(false)"
    :filtros="{
      Estado: aplicado.estado,
      Municipio: aplicado.municipio,
      Desde: aplicado.desde,
      Hasta: aplicado.hasta,
      Objeto: aplicado.tipoObjeto,
      Estatus: aplicado.estatus,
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
        <label>Desde</label>
        <select v-model="borrador.desde">
          <option value="">Inicio</option>
          <option v-for="p in periodos" :key="p" :value="p">{{ mesNombre(p) }}</option>
        </select>
      </div>
      <div class="campo">
        <label>Hasta</label>
        <select v-model="borrador.hasta">
          <option value="">Actual</option>
          <option v-for="p in periodos" :key="p" :value="p" :disabled="Boolean(borrador.desde && p < borrador.desde)">
            {{ mesNombre(p) }}
          </option>
        </select>
      </div>
      <div class="campo">
        <label>Objeto afectado</label>
        <select v-model="borrador.tipoObjeto">
          <option value="">Hitos y tramos</option>
          <option value="hito">Hito</option>
          <option value="tramo">Tramo vial</option>
        </select>
      </div>
      <div class="campo">
        <label>Estatus</label>
        <select v-model="borrador.estatus">
          <option value="">Todos</option>
          <option value="preliminar">Preliminar</option>
          <option value="activo">Activo</option>
          <option value="resuelto">Resuelto</option>
        </select>
      </div>
    </template>

    <template #kpis>
      <Kpi icono="incidencia" tono="azul" :valor="numero(tot.incidencias)" etiqueta="Incidencias registradas"
           :chip="`${numero(tot.resueltas)} resueltas`" chip-tono="verde" />
      <Kpi icono="fuego" tono="rojo" :valor="numero(tot.criticas)" etiqueta="Severidad crítica"
           :chip="pctCriticas" chip-tono="rojo" />
      <Kpi icono="prorroga" tono="naranja" :valor="numero(tot.prorrogas)" etiqueta="Prórrogas acumuladas"
           :chip="`${numero(tot.conProrroga)} inc. prorrog.`" chip-tono="naranja" />
      <Kpi icono="reloj" tono="morado" :valor="horasTexto(tot.promValCierre)" etiqueta="Prom. validación → cierre"
           :chip="tot.promDetCierre !== null ? `Det.: ${horasTexto(tot.promDetCierre)}` : 'Sin cierres'" chip-tono="azul" />
    </template>

    <template #grafico>
      <section class="tarjeta">
        <h2>Incidencias por período y severidad</h2>
        <small class="sub">{{ rangoTexto }} · columnas apiladas por severidad (crítica, media y baja).</small>
        <BarrasVerticales v-if="periodosRango.length" class="mt" :categorias="periodosRango.map(mesCorto)" :series="seriesPeriodo" :alto="235" />
        <p v-else class="vacio">Sin períodos para graficar.</p>
      </section>

      <section class="tarjeta">
        <h2>Regiones con mayor volumen</h2>
        <small class="sub">Top 6 municipios/estados según cantidad de incidencias en el filtro activo.</small>
        <BarrasHorizontales class="mt" :items="porRegion" :color="PRIMARIO" :ancho-etiqueta="155" />
        <p class="aviso info peq mt">
          <Icono nombre="info" :tam="15" />
          <span>
            Derivación territorial: en hitos se usa su estado/municipio/parroquia; en tramos se deriva desde las rutas que los transitan
            (sin ruta = «Sin región», parroquia N/A). Los promedios miden incidencias cerradas desde validación y desde detección hasta cierre.
          </span>
        </p>
      </section>
    </template>

    <template #tabla>
      <h2>Datos de salida · incidencias por región y período</h2>
      <small class="sub">{{ rangoTexto }} · ordena por columna, busca o exporta los resultados completos.</small>
      <div class="mt">
        <TablaDatos
          :filas="filas"
          :columnas="reporte.columnas"
          titulo="REP-B-01 Incidencias por región"
          :por-pagina="10"
          :resaltar="(f) => Number(f.criticas ?? 0) > 0 && f.estatus === 'activo'"
        />
      </div>
    </template>
  </ReporteMarco>
</template>

<style scoped>
.mt { margin-top: 12px; }
</style>
