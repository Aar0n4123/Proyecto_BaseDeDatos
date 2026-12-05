<script setup lang="ts">
// M-18 · REP-C-04 Perfil de visitantes y accesibilidad · Autoría: Nadibeth Buiz
// Fuentes: v_rep_c04_perfil_visitantes (país e idioma) y v_rep_c04_necesidades (necesidades declaradas). Rol: institución.
import { computed, onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { buscarReporte } from '@/config/reportes'
import { capital, numero } from '@/lib/formato'
import ReporteMarco from '@/components/ReporteMarco.vue'
import Kpi from '@/components/Kpi.vue'
import Dona from '@/components/graficos/Dona.vue'
import BarrasHorizontales from '@/components/graficos/BarrasHorizontales.vue'
import { CATEGORICA, OTROS, PRIMARIO } from '@/components/graficos/paleta'

type Fila = Record<string, any>
const reporte = buscarReporte('rep-c-04')!
const perfil = ref<Fila[]>([])
const necesidades = ref<Fila[]>([])
const borrador = reactive({ pais: '' })
const aplicado = reactive({ ...borrador })
const generando = ref(false)

async function generar(primera = false) {
  generando.value = true
  try {
    if (primera) {
      const [p, n] = await Promise.all([http.get('/c/reportes/rep-c-04'), http.get('/c/reportes/rep-c-04/necesidades')])
      perfil.value = p.data
      necesidades.value = n.data
    }
    Object.assign(aplicado, borrador)
  } catch (e) { avisar(mensajeError(e), 'error') } finally { generando.value = false }
}
onMounted(() => generar(true))

const paises = computed(() => [...new Set(perfil.value.map((f) => f.paisorigen))].sort())
const filas = computed(() => perfil.value.filter((f) => !aplicado.pais || f.paisorigen === aplicado.pais))
const nec = computed(() => necesidades.value.filter((f) => !aplicado.pais || f.paisorigen === aplicado.pais))
const suma = (l: Fila[], k: string) => l.reduce((s, f) => s + Number(f[k] ?? 0), 0)
const totVis = computed(() => suma(filas.value, 'visitantes'))
const totAcc = computed(() => suma(filas.value, 'conaccesibilidad'))

// Dona: los 4 idiomas con más visitantes en orden fijo de la paleta y el resto agrupado en «Otros»
const donut = computed(() => {
  const m = new Map<string, number>()
  filas.value.forEach((f) => m.set(f.idiomanativo, (m.get(f.idiomanativo) ?? 0) + Number(f.visitantes)))
  const orden = [...m.entries()].sort((a, b) => b[1] - a[1])
  const items = orden.slice(0, 4).map(([etiqueta, valor], i) => ({ etiqueta, valor, color: CATEGORICA[i]! }))
  const resto = orden.slice(4).reduce((s, [, v]) => s + v, 0)
  if (resto) items.push({ etiqueta: 'otros', valor: resto, color: OTROS })
  return items
})
const barrasNec = computed(() => {
  const m = new Map<string, number>()
  nec.value.forEach((f) => m.set(f.especificacion, (m.get(f.especificacion) ?? 0) + Number(f.visitantes)))
  return [...m.entries()].map(([etiqueta, valor]) => ({ etiqueta, valor })).sort((a, b) => b.valor - a.valor).slice(0, 6)
})
const porPais = computed(() => {
  const m = new Map<string, { pais: string; idiomas: Map<string, number>; vis: number; acc: number }>()
  for (const f of filas.value) {
    const a = m.get(f.paisorigen) ?? { pais: String(f.paisorigen), idiomas: new Map<string, number>(), vis: 0, acc: 0 }
    a.vis += Number(f.visitantes); a.acc += Number(f.conaccesibilidad)
    a.idiomas.set(f.idiomanativo, (a.idiomas.get(f.idiomanativo) ?? 0) + Number(f.visitantes))
    m.set(f.paisorigen, a)
  }
  return [...m.values()].map((a) => ({
    ...a, idioma: [...a.idiomas.entries()].sort((x, y) => y[1] - x[1])[0]?.[0] ?? '',
    frecuente: necesidades.value.filter((n) => n.paisorigen === a.pais).sort((x, y) => Number(y.visitantes) - Number(x.visitantes))[0]?.especificacion ?? '—',
  })).sort((a, b) => b.vis - a.vis)
})
const salida = computed(() => porPais.value.map((p) => [p.pais, p.idioma, p.vis, p.acc, p.frecuente]))
</script>

<template>
  <ReporteMarco :reporte="reporte" fuente="v_rep_c04_perfil_visitantes + v_rep_c04_necesidades" :generando="generando" @generar="generar()"
                :filtros="{ País: aplicado.pais }" :columnas="['País de origen', 'Idioma nativo', 'Visitantes', 'Con necesidad', 'Necesidad más frecuente']" :filas="salida">
    <template #filtros>
      <div class="campo"><label>País</label><select v-model="borrador.pais"><option value="">Todos</option><option v-for="p in paises" :key="p">{{ p }}</option></select></div>
      <div class="campo"><label>Período</label><select disabled><option>Todos los registrados</option></select></div>
    </template>
    <template #kpis>
      <Kpi icono="usuarios" tono="azul" :valor="numero(totVis)" etiqueta="Visitantes" />
      <Kpi icono="idioma" tono="cielo" :valor="numero(new Set(filas.map((f) => f.paisorigen)).size)" etiqueta="Países de origen" />
      <Kpi icono="accesible" tono="oro" :valor="numero(totAcc)" etiqueta="Declaran accesibilidad" :chip="(totVis ? (totAcc / totVis) * 100 : 0).toFixed(1).replace('.', ',') + ' %'" />
      <Kpi icono="idioma" tono="verde" :valor="numero(new Set(filas.map((f) => f.idiomanativo)).size)" etiqueta="Idiomas nativos" />
    </template>
    <template #grafico>
      <section class="tarjeta">
        <h2>Idioma nativo</h2>
        <small class="sub">Participación sobre el total de visitantes.</small>
        <Dona class="mt" :items="donut" :centro="numero(totVis)" subcentro="visitantes" />
      </section>
    </template>
    <template #tabla>
      <h2>Necesidades de accesibilidad declaradas</h2>
      <small class="sub">{{ suma(nec, 'visitantes') }} en total; un visitante puede declarar varias (atributo multivaluado).</small>
      <BarrasHorizontales class="mt" :items="barrasNec" :color="PRIMARIO" :ancho-etiqueta="190" />
      <div class="separador" />
      <h2>Datos de salida · por país de origen</h2>
      <small class="sub">Visitantes registrados, con al menos una necesidad declarada.</small>
      <div class="tabla-marco mt">
        <table class="tabla">
          <thead><tr><th>País de origen</th><th>Idioma nativo</th><th class="num">Visitantes</th><th class="num">Con necesidad</th><th>Necesidad más frecuente</th></tr></thead>
          <tbody>
            <tr v-for="p in porPais" :key="p.pais"><td class="fuerte">{{ p.pais }}</td><td>{{ capital(p.idioma) }}</td><td class="num">{{ p.vis }}</td><td class="num">{{ p.acc }}</td><td class="peq">{{ p.frecuente }}</td></tr>
          </tbody>
          <tfoot><tr><td colspan="2">Total</td><td class="num">{{ totVis }}</td><td class="num">{{ totAcc }}</td><td></td></tr></tfoot>
        </table>
      </div>
    </template>
  </ReporteMarco>
</template>

<style scoped>
.mt { margin-top: 12px; }
</style>
