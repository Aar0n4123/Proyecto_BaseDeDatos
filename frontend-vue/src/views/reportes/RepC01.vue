<script setup lang="ts">
// M-15 · REP-C-01 Afluencia y recaudación por hito · Autoría: Nadibeth Buiz
// Fuente: v_rep_c01_afluencia_hito (una fila por hito y mes). Rol: institución y funcionario.
import { computed, onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { buscarReporte } from '@/config/reportes'
import { dinero, mesCorto, mesNombre, numero } from '@/lib/formato'
import ReporteMarco from '@/components/ReporteMarco.vue'
import Kpi from '@/components/Kpi.vue'
import BarrasVerticales from '@/components/graficos/BarrasVerticales.vue'
import { ESTATUS } from '@/components/graficos/paleta'

type Fila = Record<string, any>
const reporte = buscarReporte('rep-c-01')!
const datos = ref<Fila[]>([])
const borrador = reactive({ estado: '', municipio: '', desde: '', hasta: '' })
const aplicado = reactive({ ...borrador })
const generando = ref(false)

async function generar(primera = false) {
  generando.value = true
  try {
    if (primera || !datos.value.length) datos.value = (await http.get('/c/reportes/rep-c-01')).data
    if (primera) { borrador.desde = meses.value[0] ?? ''; borrador.hasta = meses.value.at(-1) ?? '' }
    Object.assign(aplicado, borrador)
  } catch (e) { avisar(mensajeError(e), 'error') } finally { generando.value = false }
}
onMounted(() => generar(true))

const meses = computed(() => [...new Set(datos.value.map((f) => String(f.mes)))].sort())
const estados = computed(() => [...new Set(datos.value.map((f) => f.estado))].sort())
const municipios = computed(() => [...new Set(datos.value.filter((f) => !borrador.estado || f.estado === borrador.estado).map((f) => f.municipio))].sort())
const filas = computed(() => datos.value.filter((f) => (!aplicado.estado || f.estado === aplicado.estado) && (!aplicado.municipio || f.municipio === aplicado.municipio)
  && (!aplicado.desde || f.mes >= aplicado.desde) && (!aplicado.hasta || f.mes <= aplicado.hasta)))
const suma = (lista: Fila[], k: string) => lista.reduce((s, f) => s + Number(f[k] ?? 0), 0)
const tot = computed(() => ({
  emit: suma(filas.value, 'credencialesemitidas'), canj: suma(filas.value, 'canjeadas'), canc: suma(filas.value, 'canceladas'),
  venc: suma(filas.value, 'vencidas'), benef: suma(filas.value, 'beneficiariosatendidos'), monto: suma(filas.value, 'montorecaudado'),
}))
const pct = (a: number, b: number) => (b ? (a / b) * 100 : 0)

const mesesRango = computed(() => meses.value.filter((m) => (!aplicado.desde || m >= aplicado.desde) && (!aplicado.hasta || m <= aplicado.hasta)))
const porMes = (k: string) => mesesRango.value.map((m) => suma(filas.value.filter((f) => f.mes === m), k))
const series = computed(() => [
  { nombre: 'Canjeadas', color: ESTATUS.canjeadas, valores: porMes('canjeadas') },
  { nombre: 'Vencidas', color: ESTATUS.vencidas, valores: porMes('vencidas') },
  { nombre: 'Canceladas', color: ESTATUS.canceladas, valores: porMes('canceladas') },
])

const porHito = computed(() => {
  const m = new Map<string, Fila>()
  for (const f of filas.value) {
    const k = `${f.estado}|${f.municipio}|${f.parroquia}|${f.hito}`
    const a = m.get(k) ?? { hito: f.hito, municipio: f.municipio, parroquia: f.parroquia, emit: 0, canj: 0, canc: 0, venc: 0, benef: 0, monto: 0 }
    a.emit += Number(f.credencialesemitidas); a.canj += Number(f.canjeadas); a.canc += Number(f.canceladas); a.venc += Number(f.vencidas)
    a.benef += Number(f.beneficiariosatendidos); a.monto += Number(f.montorecaudado)
    m.set(k, a)
  }
  return [...m.values()].sort((a, b) => b.monto - a.monto)
})
const rango = computed(() => aplicado.desde === aplicado.hasta ? mesNombre(aplicado.desde) : `${mesNombre(aplicado.desde)} a ${mesNombre(aplicado.hasta)}`)
const salida = computed(() => porHito.value.map((h) => [h.hito, h.municipio, h.parroquia, h.emit, h.canj, h.canc, h.venc, h.benef, h.monto.toFixed(2), pct(h.canj, h.emit).toFixed(1)]))
</script>

<template>
  <ReporteMarco :reporte="reporte" fuente="v_rep_c01_afluencia_hito" :generando="generando" @generar="generar()"
                :filtros="{ Estado: aplicado.estado, Municipio: aplicado.municipio, Desde: aplicado.desde, Hasta: aplicado.hasta }"
                :columnas="['Hito', 'Municipio', 'Parroquia', 'Emitidas', 'Canjeadas', 'Canceladas', 'Vencidas', 'Beneficiarios', 'Monto', '% canje']" :filas="salida">
    <template #filtros>
      <div class="campo"><label>Estado</label><select v-model="borrador.estado" @change="borrador.municipio = ''"><option value="">Todos</option><option v-for="e in estados" :key="e">{{ e }}</option></select></div>
      <div class="campo"><label>Municipio</label><select v-model="borrador.municipio"><option value="">Todos</option><option v-for="m in municipios" :key="m">{{ m }}</option></select></div>
      <div class="campo"><label>Desde</label><select v-model="borrador.desde"><option v-for="m in meses" :key="m" :value="m">{{ mesNombre(m) }}</option></select></div>
      <div class="campo"><label>Hasta</label><select v-model="borrador.hasta"><option v-for="m in meses" :key="m" :value="m" :disabled="m < borrador.desde">{{ mesNombre(m) }}</option></select></div>
    </template>
    <template #kpis>
      <Kpi icono="credencial" tono="azul" :valor="numero(tot.emit)" etiqueta="Credenciales emitidas" />
      <Kpi icono="check" tono="verde" :valor="numero(tot.canj)" etiqueta="Canjeadas" :chip="pct(tot.canj, tot.emit).toFixed(1).replace('.', ',') + ' %'" />
      <Kpi icono="usuarios" tono="naranja" :valor="numero(tot.benef)" etiqueta="Beneficiarios" />
      <Kpi icono="dinero" tono="morado" :valor="dinero(tot.monto)" etiqueta="Monto abonado" />
    </template>
    <template #grafico>
      <section class="tarjeta">
        <h2>Credenciales emitidas por mes</h2>
        <small class="sub">Total sobre cada columna; color según el estatus final.</small>
        <BarrasVerticales class="mt" :categorias="mesesRango.map(mesCorto)" :series="series" :alto="250" />
      </section>
    </template>
    <template #tabla>
      <h2>Datos de salida · {{ rango }}</h2>
      <small class="sub">Por hito, con su municipio y parroquia{{ aplicado.estado ? ` (estado: ${aplicado.estado})` : '' }}.</small>
      <div class="tabla-marco mt">
        <table class="tabla">
          <thead><tr><th>Hito · municipio · parroquia</th><th class="num">Emit.</th><th class="num">Canj.</th><th class="num">Canc.</th><th class="num">Venc.</th><th class="num">Benef.</th><th class="num">Monto</th><th class="num">% canje</th></tr></thead>
          <tbody>
            <tr v-for="h in porHito" :key="h.hito + h.parroquia">
              <td><strong>{{ h.hito }}</strong><div class="mini tenue">{{ h.municipio }} · {{ h.parroquia }}</div></td>
              <td class="num">{{ h.emit }}</td><td class="num">{{ h.canj }}</td><td class="num">{{ h.canc }}</td><td class="num">{{ h.venc }}</td>
              <td class="num">{{ h.benef }}</td><td class="num">{{ dinero(h.monto) }}</td><td class="num">{{ pct(h.canj, h.emit).toFixed(1).replace('.', ',') }} %</td>
            </tr>
            <tr v-if="!porHito.length"><td colspan="8" class="vacio">Sin datos para esos filtros.</td></tr>
          </tbody>
          <tfoot v-if="porHito.length"><tr><td>Total</td><td class="num">{{ tot.emit }}</td><td class="num">{{ tot.canj }}</td><td class="num">{{ tot.canc }}</td><td class="num">{{ tot.venc }}</td><td class="num">{{ tot.benef }}</td><td class="num">{{ dinero(tot.monto) }}</td><td class="num">{{ pct(tot.canj, tot.emit).toFixed(1).replace('.', ',') }} %</td></tr></tfoot>
        </table>
      </div>
    </template>
  </ReporteMarco>
</template>

<style scoped>
.mt { margin-top: 12px; }
</style>
