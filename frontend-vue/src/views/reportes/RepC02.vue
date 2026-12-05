<script setup lang="ts">
// M-16 · REP-C-02 Demanda de servicios en ruta · Autoría: Nadibeth Buiz
// Fuente: v_rep_c02_demanda_servicios. Rol: institución (ve todo); comercio y guía ven solo lo suyo.
import { computed, onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { avisar } from '@/stores/ui'
import { buscarReporte } from '@/config/reportes'
import { capital, dinero, mesNombre, numero } from '@/lib/formato'
import ReporteMarco from '@/components/ReporteMarco.vue'
import Kpi from '@/components/Kpi.vue'
import BarrasHorizontales from '@/components/graficos/BarrasHorizontales.vue'
import { CATEGORICA, PRIMARIO } from '@/components/graficos/paleta'

type Fila = Record<string, any>
const reporte = buscarReporte('rep-c-02')!
const datos = ref<Fila[]>([])
const borrador = reactive({ periodo: '', tipoOferente: '', tipologia: '' })
const aplicado = reactive({ ...borrador })
const generando = ref(false)
const propias = computed(() => reporte.soloPropias?.roles.includes(sesion.usuario!.tipoActor))

async function generar(primera = false) {
  generando.value = true
  try {
    if (primera) {
      const todo: Fila[] = (await http.get('/c/reportes/rep-c-02')).data
      datos.value = propias.value ? todo.filter((f) => Number(f.idusuariooferente) === sesion.usuario!.idUsuario) : todo
    }
    Object.assign(aplicado, borrador)
  } catch (e) { avisar(mensajeError(e), 'error') } finally { generando.value = false }
}
onMounted(() => generar(true))

const periodos = computed(() => [...new Set(datos.value.map((f) => String(f.periodo)))].sort().reverse())
const tipologias = computed(() => [...new Set(datos.value.map((f) => f.tipologia))].sort())
const filas = computed(() => datos.value.filter((f) => (!aplicado.periodo || f.periodo === aplicado.periodo)
  && (!aplicado.tipoOferente || f.tipooferente === aplicado.tipoOferente) && (!aplicado.tipologia || f.tipologia === aplicado.tipologia)))
const suma = (l: Fila[], k: string) => l.reduce((s, f) => s + Number(f[k] ?? 0), 0)
const tot = computed(() => ({ res: suma(filas.value, 'reservas'), ben: suma(filas.value, 'beneficiarios'), monto: suma(filas.value, 'montoabonado'),
  oferentes: new Set(filas.value.map((f) => f.identificadoroferente)).size }))

const porTipologia = computed(() => {
  const m = new Map<string, number>()
  filas.value.forEach((f) => m.set(f.tipologia, (m.get(f.tipologia) ?? 0) + Number(f.reservas)))
  return [...m.entries()].map(([etiqueta, valor]) => ({ etiqueta: capital(etiqueta), valor })).sort((a, b) => b.valor - a.valor)
})
const TIPOS = ['comercio', 'guia', 'institucion']
const NOMBRE_TIPO: Record<string, string> = { comercio: 'Comercio', guia: 'Guía', institucion: 'Institución' }
const participacion = computed(() => TIPOS.map((t, i) => ({ t, color: CATEGORICA[i]!, v: suma(filas.value.filter((f) => f.tipooferente === t), 'reservas') }))
  .map((x) => ({ ...x, pct: tot.value.res ? (x.v / tot.value.res) * 100 : 0 })))
const porServicio = computed(() => {
  const m = new Map<string, Fila>()
  for (const f of filas.value) {
    const a = m.get(f.codigoservicio) ?? { ...f, reservas: 0, beneficiarios: 0, montoabonado: 0 }
    a.reservas += Number(f.reservas); a.beneficiarios += Number(f.beneficiarios); a.montoabonado += Number(f.montoabonado)
    m.set(f.codigoservicio, a)
  }
  return [...m.values()].sort((a, b) => b.reservas - a.reservas || b.montoabonado - a.montoabonado)
})
const TONO: Record<string, string> = { comercio: 'azul', guia: 'oro', institucion: 'morado' }
const salida = computed(() => porServicio.value.map((s) => [NOMBRE_TIPO[s.tipooferente] ?? s.tipooferente, s.identificadoroferente, s.oferente, s.codigoservicio, s.servicio, s.tipologia, s.reservas, s.beneficiarios, Number(s.montoabonado).toFixed(2)]))
</script>

<template>
  <ReporteMarco :reporte="reporte" fuente="v_rep_c02_demanda_servicios" :generando="generando" @generar="generar()"
                :filtros="{ Período: aplicado.periodo, 'Tipo de oferente': aplicado.tipoOferente, Tipología: aplicado.tipologia }"
                :columnas="['Tipo de oferente', 'RIF / RTN', 'Oferente', 'Código', 'Servicio', 'Tipología', 'Reservas', 'Beneficiarios', 'Monto']" :filas="salida">
    <template #filtros>
      <div class="campo"><label>Período</label><select v-model="borrador.periodo"><option value="">Todo el período</option><option v-for="p in periodos" :key="p" :value="p">{{ mesNombre(p) }}</option></select></div>
      <div class="campo"><label>Tipo de oferente</label><select v-model="borrador.tipoOferente" :disabled="propias"><option value="">Todos</option><option v-for="t in TIPOS" :key="t" :value="t">{{ NOMBRE_TIPO[t] }}</option></select></div>
      <div class="campo"><label>Tipología</label><select v-model="borrador.tipologia"><option value="">Todas</option><option v-for="t in tipologias" :key="t" :value="t">{{ capital(t) }}</option></select></div>
    </template>
    <template #kpis>
      <Kpi icono="credencial" tono="azul" :valor="numero(tot.res)" etiqueta="Reservas" />
      <Kpi icono="usuarios" tono="naranja" :valor="numero(tot.ben)" etiqueta="Beneficiarios" />
      <Kpi icono="dinero" tono="morado" :valor="dinero(tot.monto)" etiqueta="Monto abonado" />
      <Kpi icono="servicios" tono="verde" :valor="numero(tot.oferentes)" etiqueta="Oferentes" />
    </template>
    <template #grafico>
      <section class="tarjeta">
        <h2>Reservas por tipología</h2>
        <small class="sub">{{ aplicado.periodo ? mesNombre(aplicado.periodo) : 'Todo el período' }} · {{ numero(tot.res) }} reservas en total.</small>
        <BarrasHorizontales class="mt" :items="porTipologia" :color="PRIMARIO" />
        <div class="separador" />
        <h3>Participación por tipo de oferente</h3>
        <div class="barra-part mt" role="img" :aria-label="participacion.map((p) => `${NOMBRE_TIPO[p.t]} ${p.pct.toFixed(0)} %`).join(', ')">
          <span v-for="p in participacion.filter((x) => x.v > 0)" :key="p.t" :style="{ width: p.pct + '%', background: p.color }" :title="`${NOMBRE_TIPO[p.t]}: ${p.v} reservas`" />
        </div>
        <div class="leyenda-part">
          <span v-for="p in participacion" :key="p.t"><i :style="{ background: p.color }" />{{ NOMBRE_TIPO[p.t] }} {{ p.pct.toFixed(0) }} %</span>
        </div>
      </section>
    </template>
    <template #tabla>
      <h2>Datos de salida · servicios más reservados</h2>
      <small class="sub">Oferente identificado por RIF o RTN + licencia{{ propias ? ' · solo tus servicios' : '' }}.</small>
      <div class="tabla-marco mt">
        <table class="tabla">
          <thead><tr><th>Oferente y servicio</th><th>Tipología</th><th class="num">Reservas</th><th class="num">Benef.</th><th class="num">Monto</th></tr></thead>
          <tbody>
            <tr v-for="s in porServicio" :key="s.codigoservicio">
              <td>
                <div class="fila"><span class="chip mini-chip" :class="TONO[s.tipooferente]">{{ NOMBRE_TIPO[s.tipooferente] }}</span><span class="mini tenue mono">{{ s.identificadoroferente }}</span></div>
                <strong>{{ s.oferente }}</strong><div class="mini tenue">{{ s.servicio }}</div>
              </td>
              <td class="cap">{{ s.tipologia }}</td><td class="num">{{ s.reservas }}</td><td class="num">{{ s.beneficiarios }}</td><td class="num">{{ dinero(s.montoabonado) }}</td>
            </tr>
            <tr v-if="!porServicio.length"><td colspan="5" class="vacio">Sin reservas para esos filtros.</td></tr>
          </tbody>
          <tfoot v-if="porServicio.length"><tr><td colspan="2">Total</td><td class="num">{{ tot.res }}</td><td class="num">{{ tot.ben }}</td><td class="num">{{ dinero(tot.monto) }}</td></tr></tfoot>
        </table>
      </div>
    </template>
  </ReporteMarco>
</template>

<style scoped>
.mt { margin-top: 12px; }
.cap { text-transform: capitalize; }
.mini-chip { font-size: 10.5px; padding: 1px 7px; }
.barra-part { display: flex; gap: 2px; height: 14px; border-radius: 4px; overflow: hidden; background: #eef1f6; }
.barra-part span { display: block; height: 100%; }
.leyenda-part { display: flex; gap: 14px; flex-wrap: wrap; margin-top: 8px; font-size: 11.5px; color: var(--texto-2); }
.leyenda-part span { display: inline-flex; align-items: center; gap: 6px; }
.leyenda-part i { width: 9px; height: 9px; border-radius: 2px; }
</style>
