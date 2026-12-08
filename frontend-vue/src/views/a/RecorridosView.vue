<script setup lang="ts">
// Módulo A · M-29 y M-30 · ¿Estará abierto cuando llegue? (VA-A-04), iniciar una ruta y
// terminarla como completada o abandonada (REQ-A-08). RR-A-08 y la seguridad por fila los
// valida la base; los avisos de hitos no disponibles (VA-A-01) llegan al centro de
// notificaciones · Autoría: Stephany Trias
import { computed, onMounted, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { numero } from '@/lib/formato'
import type { Columna } from '@/config/reportes'
import TablaDatos from '@/components/TablaDatos.vue'
import Icono from '@/components/Icono.vue'
import Kpi from '@/components/Kpi.vue'

type Fila = Record<string, any>
const recorridos = ref<Fila[]>([])
const rutas = ref<Fila[]>([])
const rutaSel = ref('')
const enviando = ref(false)

// ---------------- M-29 · VA-A-04 ¿Estará abierto cuando llegue?
const hoy = () => { const d = new Date(); d.setMinutes(d.getMinutes() - d.getTimezoneOffset()); return d.toISOString().slice(0, 10) }
const fecha = ref(hoy())
const salida = ref('09:00')
const plan = ref<{ etapas: Fila[]; cerrados: number; sugerencia: string | null } | null>(null)
const calculando = ref(false)
const hhmm = (iso: string) => String(iso ?? '').slice(11, 16)
async function calcular() {
  if (!rutaSel.value) return
  const [estado, municipio, ruta] = rutaSel.value.split('|')
  calculando.value = true
  try { plan.value = (await http.get('/a/abierto-al-llegar', { params: { estado, municipio, ruta, fecha: fecha.value, salida: salida.value } })).data }
  catch (e) { plan.value = null; avisar(mensajeError(e), 'error') } finally { calculando.value = false }
}
async function usarSugerencia() {
  if (!plan.value?.sugerencia) return
  salida.value = plan.value.sugerencia.slice(0, 5)
  await calcular()
}
function tono(e: Fila) {
  if (!e.hito) return 'cielo'
  return e.abierto ? 'verde' : String(e.situacion).startsWith('No disponible') ? 'rojo' : 'naranja'
}

const columnas: Columna[] = [
  { clave: 'ruta', titulo: 'Ruta' }, { clave: 'municipio', titulo: 'Municipio' }, { clave: 'estado', titulo: 'Estado' },
  { clave: 'inicio', titulo: 'Inicio', tipo: 'fechahora' }, { clave: 'fin', titulo: 'Fin', tipo: 'fechahora' },
  { clave: 'minutos', titulo: 'Duración (min)', tipo: 'numero' }, { clave: 'estatus', titulo: 'Estatus' },
]
const claveRuta = (r: Fila) => [r.estado, r.municipio, r.ruta].join('|')

async function cargar() {
  try {
    const [r, c] = await Promise.all([http.get('/a/mis-recorridos'), http.get('/a/catalogos')])
    recorridos.value = r.data
    rutas.value = c.data.rutas
  } catch (e) { avisar(mensajeError(e), 'error') }
}
onMounted(cargar)
const cuenta = (s: string) => recorridos.value.filter((r) => r.estatus === s).length
const enCurso = computed(() => recorridos.value.filter((r) => r.estatus === 'en curso'))

async function iniciar() {
  if (!rutaSel.value) return
  const [estado, municipio, ruta] = rutaSel.value.split('|')
  enviando.value = true
  try { avisar((await http.post('/a/recorridos', { estado, municipio, ruta })).data.mensaje); rutaSel.value = ''; plan.value = null; await cargar() }
  catch (e) { avisar(mensajeError(e), 'error') } finally { enviando.value = false }
}
async function terminar(r: Fila, estatus: 'completado' | 'abandonado') {
  try { avisar((await http.put('/a/recorridos/terminar', { inicio: r.inicio, estatus })).data.mensaje); await cargar() }
  catch (e) { avisar(mensajeError(e), 'error') }
}
</script>

<template>
  <div class="pila">
    <div class="kpis">
      <Kpi icono="recorrido" tono="azul" :valor="numero(recorridos.length)" etiqueta="Recorridos" />
      <Kpi icono="reloj" tono="naranja" :valor="numero(cuenta('en curso'))" etiqueta="En curso" />
      <Kpi icono="check" tono="verde" :valor="numero(cuenta('completado'))" etiqueta="Completados" />
      <Kpi icono="x" tono="oro" :valor="numero(cuenta('abandonado'))" etiqueta="Abandonados" />
    </div>
    <section class="tarjeta">
      <h2>¿Estará abierto cuando llegue? · Iniciar un recorrido</h2>
      <small class="sub">VA-A-04 · antes de salir, calcula la hora de llegada a cada hito (traslados + permanencias de las etapas) y la compara con su horario de ese día.</small>
      <div class="fila inicio">
        <div class="campo crece"><label>Ruta</label>
          <select v-model="rutaSel" @change="plan = null"><option value="" disabled>Elige una ruta</option><option v-for="r in rutas" :key="claveRuta(r)" :value="claveRuta(r)">{{ r.ruta }} · {{ r.municipio }}, {{ r.estado }}</option></select></div>
        <div class="campo"><label>Fecha</label><input v-model="fecha" type="date" @change="plan = null" /></div>
        <div class="campo"><label>Hora de salida</label><input v-model="salida" type="time" @change="plan = null" /></div>
        <button class="boton secundario" :disabled="!rutaSel || calculando" @click="calcular"><Icono nombre="reloj" :tam="15" />{{ calculando ? 'Calculando…' : '¿Estará abierto?' }}</button>
        <button class="boton" :disabled="!rutaSel || enviando" @click="iniciar"><Icono nombre="recorrido" :tam="15" />Iniciar</button>
      </div>

      <template v-if="plan">
        <p v-if="plan.cerrados === 0" class="aviso exito mt"><Icono nombre="check" :tam="15" />
          <span>Saliendo el {{ fecha }} a las <b>{{ salida }}</b>, todos los hitos de la ruta estarán abiertos cuando llegues.</span></p>
        <p v-else class="aviso alerta mt"><Icono nombre="incidencia" :tam="15" />
          <span><b>{{ plan.cerrados }}</b> {{ plan.cerrados === 1 ? 'hito estará cerrado' : 'hitos estarán cerrados' }} cuando llegues.
            <template v-if="plan.sugerencia"> Si sales a las <b>{{ plan.sugerencia.slice(0, 5) }}</b>, todos estarán abiertos.</template>
            <template v-else> Ninguna hora de salida de ese día los deja todos abiertos: prueba otra fecha o salta esa etapa.</template></span>
          <button v-if="plan.sugerencia" class="boton mini" @click="usarSugerencia">Usar {{ plan.sugerencia.slice(0, 5) }}</button></p>
        <div class="tabla-marco mt">
          <table class="tabla">
            <thead><tr><th class="num">Etapa</th><th>Destino</th><th>Llegada</th><th class="num">Permanencia</th><th>Día</th><th>Horario ese día</th><th>Situación</th></tr></thead>
            <tbody>
              <tr v-for="e in plan.etapas" :key="e.orden">
                <td class="num">{{ e.orden }}</td>
                <td>{{ e.hito ?? `Parada ${e.parada}` }}</td>
                <td class="mono">{{ hhmm(e.llegada) }}</td>
                <td class="num">{{ e.permanencia }} min</td>
                <td>{{ e.dia }}</td>
                <td>{{ !e.hito ? '—' : e.libreacceso ? 'Libre acceso' : (e.horario ? String(e.horario).split(',').join(' y ') : 'No abre') }}</td>
                <td><span class="chip" :class="tono(e)">{{ e.situacion }}</span></td>
              </tr>
            </tbody>
          </table>
        </div>
      </template>
      <div v-for="r in enCurso" :key="r.inicio" class="aviso info en-curso">
        <Icono nombre="reloj" :tam="15" /><span>En curso: <b>{{ r.ruta }}</b></span>
        <button class="boton mini" @click="terminar(r, 'completado')">Completar</button>
        <button class="boton secundario mini" @click="terminar(r, 'abandonado')">Abandonar</button>
      </div>
    </section>
    <section class="tarjeta">
      <h2>Historial de recorridos</h2>
      <TablaDatos :filas="recorridos" :columnas="columnas" />
    </section>
  </div>
</template>

<style scoped>
.kpis { display: grid; grid-template-columns: repeat(auto-fit, minmax(190px, 1fr)); gap: 12px; }
.inicio { gap: 12px; align-items: flex-end; margin-top: 12px; }
.crece { flex: 1; }
.en-curso { margin-top: 10px; display: flex; align-items: center; gap: 10px; }
.en-curso span { flex: 1; }
.mt { margin-top: 12px; }
.inicio { flex-wrap: wrap; }
.aviso.alerta, .aviso.exito { display: flex; align-items: center; gap: 10px; }
.aviso.alerta span { flex: 1; }
</style>
