<script setup lang="ts">
// M-19 · REP-C-05 Control de validaciones · Autoría: Nadibeth Buiz
// Fuentes: v_rep_c05_control_validaciones (por validador y día) y v_rep_c05_canjes_por_hora.
// Rol: comercio y guía (solo sus validaciones) e institución (todas).
import { computed, onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { avisar } from '@/stores/ui'
import { buscarReporte } from '@/config/reportes'
import { DIAS_CORTOS, aFecha, fecha, numero } from '@/lib/formato'
import ReporteMarco from '@/components/ReporteMarco.vue'
import Kpi from '@/components/Kpi.vue'
import BarrasVerticales from '@/components/graficos/BarrasVerticales.vue'
import { PRIMARIO, PRIMARIO_TENUE } from '@/components/graficos/paleta'

type Fila = Record<string, any>
const reporte = buscarReporte('rep-c-05')!
const datos = ref<Fila[]>([])
const horas = ref<Fila[]>([])
const propias = computed(() => reporte.soloPropias?.roles.includes(sesion.usuario!.tipoActor))
const borrador = reactive({ validador: '', desde: '', hasta: '' })
const aplicado = reactive({ ...borrador })
const generando = ref(false)

async function generar(primera = false) {
  generando.value = true
  try {
    if (primera) {
      const [d, h] = await Promise.all([http.get('/c/reportes/rep-c-05'), http.get('/c/reportes/rep-c-05/horas')])
      const mio = (f: Fila) => !propias.value || Number(f.idusuariovalidador) === sesion.usuario!.idUsuario
      datos.value = (d.data as Fila[]).filter(mio)
      horas.value = (h.data as Fila[]).filter(mio)
      const fechas = datos.value.map((f) => String(f.fecha)).sort()
      borrador.desde = fechas[0] ?? ''
      borrador.hasta = fechas.at(-1) ?? ''
      if (propias.value) borrador.validador = String(sesion.usuario!.idUsuario)
    }
    Object.assign(aplicado, borrador)
  } catch (e) { avisar(mensajeError(e), 'error') } finally { generando.value = false }
}
onMounted(() => generar(true))

const validadores = computed(() => {
  const m = new Map<string, Fila>()
  datos.value.forEach((f) => m.set(String(f.idusuariovalidador), { id: String(f.idusuariovalidador), nombre: f.validador, tipo: f.tipovalidador }))
  return [...m.values()].sort((a, b) => a.nombre.localeCompare(b.nombre))
})
const enRango = (f: Fila, k: string) => (!aplicado.validador || String(f.idusuariovalidador) === aplicado.validador)
  && (!aplicado.desde || String(f[k]) >= aplicado.desde) && (!aplicado.hasta || String(f[k]) <= aplicado.hasta)
const filas = computed(() => datos.value.filter((f) => enRango(f, 'fecha')))
const suma = (l: Fila[], k: string) => l.reduce((s, f) => s + Number(f[k] ?? 0), 0)
const tot = computed(() => ({ asig: suma(filas.value, 'asignadas'), canj: suma(filas.value, 'canjeadas'), pend: suma(filas.value, 'pendientes'),
  venc: suma(filas.value, 'vencidas'), canc: suma(filas.value, 'canceladas'), ben: suma(filas.value, 'beneficiariosatendidos') }))

const HORAS = Array.from({ length: 14 }, (_, i) => i + 6) // 06:00 a 19:00
const canjesHora = computed(() => HORAS.map((h) => suma(horas.value.filter((f) => enRango(f, 'fecha') && Number(f.hora) === h), 'canjes')))
const pico = computed(() => { const m = Math.max(...canjesHora.value); return m > 0 ? canjesHora.value.indexOf(m) : null })
const porFecha = computed(() => {
  const m = new Map<string, Fila>()
  for (const f of filas.value) {
    const a = m.get(f.fecha) ?? { fecha: f.fecha, asig: 0, canj: 0, pend: 0, venc: 0, ben: 0, pico: '' }
    a.asig += Number(f.asignadas); a.canj += Number(f.canjeadas); a.pend += Number(f.pendientes); a.venc += Number(f.vencidas); a.ben += Number(f.beneficiariosatendidos)
    a.pico = a.pico || f.horapico || ''
    m.set(f.fecha, a)
  }
  return [...m.values()].sort((a, b) => String(b.fecha).localeCompare(String(a.fecha)))
})
const nombreValidador = computed(() => validadores.value.find((v) => v.id === aplicado.validador)?.nombre ?? 'todos los validadores')
const hoyIso = new Date().toLocaleDateString('sv')
const dia = (v: string) => { const f = aFecha(v); return f ? `${DIAS_CORTOS[f.getDay()]} ${fecha(v).slice(0, 5)}` : v }
const salida = computed(() => porFecha.value.map((f) => [f.fecha, f.asig, f.canj, f.pend, f.venc, f.ben, f.pico]))
</script>

<template>
  <ReporteMarco :reporte="reporte" fuente="v_rep_c05_control_validaciones + v_rep_c05_canjes_por_hora" :generando="generando" @generar="generar()"
                :filtros="{ Validador: nombreValidador, Desde: aplicado.desde, Hasta: aplicado.hasta }"
                :columnas="['Fecha', 'Asignadas', 'Canjeadas', 'Pendientes', 'Vencidas', 'Beneficiarios', 'Hora pico']" :filas="salida">
    <template #filtros>
      <div class="campo ancho"><label>Validador</label>
        <select v-model="borrador.validador" :disabled="propias"><option value="">Todos</option><option v-for="v in validadores" :key="v.id" :value="v.id">{{ v.nombre }} · {{ v.tipo === 'guia' ? 'guía' : 'comercio' }}</option></select>
      </div>
      <div class="campo"><label>Desde</label><input v-model="borrador.desde" type="date" /></div>
      <div class="campo"><label>Hasta</label><input v-model="borrador.hasta" type="date" :min="borrador.desde" /></div>
    </template>
    <template #kpis>
      <Kpi icono="credencial" tono="azul" :valor="numero(tot.asig)" etiqueta="Asignadas" />
      <Kpi icono="check" tono="verde" :valor="numero(tot.canj)" etiqueta="Canjeadas" :chip="(tot.asig ? (tot.canj / tot.asig) * 100 : 0).toFixed(1).replace('.', ',') + ' %'" />
      <Kpi icono="reloj" tono="cielo" :valor="numero(tot.pend)" etiqueta="Pendientes" />
      <Kpi icono="x" tono="rojo" :valor="numero(tot.venc)" etiqueta="Vencidas sin uso" />
      <Kpi icono="usuarios" tono="oro" :valor="numero(tot.ben)" etiqueta="Beneficiarios" />
    </template>
    <template #grafico>
      <section class="tarjeta">
        <h2>Canjes por hora</h2>
        <small class="sub">{{ pico !== null ? `Hora pico: ${String(HORAS[pico]).padStart(2, '0')}:00 a ${String(HORAS[pico]! + 1).padStart(2, '0')}:00 (${canjesHora[pico]} canjes)` : 'Sin canjes en el rango' }}.</small>
        <div class="leyenda-pico"><span><i class="pico" />Hora pico</span><span><i />Resto de las horas</span></div>
        <BarrasVerticales :categorias="HORAS.map(String)" :series="[{ nombre: 'Canjes', color: PRIMARIO_TENUE, valores: canjesHora }]" :resaltar="pico"
                          :color-resaltado="PRIMARIO" :alto="240" :leyenda="false" />
      </section>
    </template>
    <template #tabla>
      <h2>Datos de salida por fecha</h2>
      <small class="sub">Validador: {{ nombreValidador }}.</small>
      <div class="tabla-marco mt">
        <table class="tabla">
          <thead><tr><th>Fecha</th><th class="num">Asign.</th><th class="num">Canj.</th><th class="num">Pend.</th><th class="num">Venc.</th><th class="num">Benef.</th><th class="num">Pico</th></tr></thead>
          <tbody>
            <tr v-for="f in porFecha" :key="f.fecha">
              <td class="fuerte">{{ dia(f.fecha) }}<span v-if="f.fecha === hoyIso" class="tenue"> (hoy)</span></td>
              <td class="num">{{ f.asig }}</td><td class="num">{{ f.canj }}</td><td class="num">{{ f.pend }}</td><td class="num">{{ f.venc }}</td><td class="num">{{ f.ben }}</td><td class="num">{{ f.pico ? String(f.pico).slice(0, 5) : '—' }}</td>
            </tr>
            <tr v-if="!porFecha.length"><td colspan="7" class="vacio">Sin credenciales asignadas en el rango.</td></tr>
          </tbody>
          <tfoot v-if="porFecha.length"><tr><td>Total</td><td class="num">{{ tot.asig }}</td><td class="num">{{ tot.canj }}</td><td class="num">{{ tot.pend }}</td><td class="num">{{ tot.venc }}</td><td class="num">{{ tot.ben }}</td><td class="num">{{ pico !== null ? String(HORAS[pico]).padStart(2, '0') + ':00' : '—' }}</td></tr></tfoot>
        </table>
      </div>
    </template>
  </ReporteMarco>
</template>

<style scoped>
.mt { margin-top: 12px; }
.ancho { width: 260px !important; }
.leyenda-pico { display: flex; gap: 14px; font-size: 11.5px; color: var(--texto-2); margin: 10px 0 4px; }
.leyenda-pico span { display: inline-flex; align-items: center; gap: 6px; }
.leyenda-pico i { width: 9px; height: 9px; border-radius: 2px; background: #b9c4e4; }
.leyenda-pico i.pico { background: #1e3a8a; }
</style>
