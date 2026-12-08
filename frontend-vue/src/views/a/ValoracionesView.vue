<script setup lang="ts">
// Módulo A · Valoraciones (REQ-A-10): mis evaluaciones, evaluar una ruta completada o un hito
// visitado (RR-A-09 en 04a) y CON-04 · valoraciones de una ruta (M-12, también para la
// institución, que solo consulta) · Autoría: Stephany Trias
import { computed, onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { avisar } from '@/stores/ui'
import { numero } from '@/lib/formato'
import type { Columna } from '@/config/reportes'
import TablaDatos from '@/components/TablaDatos.vue'
import Icono from '@/components/Icono.vue'
import Kpi from '@/components/Kpi.vue'

type Fila = Record<string, any>
const esVisitante = computed(() => sesion.usuario?.tipoActor === 'visitante')
const mias = ref<Fila[]>([])
const hitos = ref<Fila[]>([])
const rutas = ref<Fila[]>([])
const enviando = ref(false)
const form = reactive({ tipo: 'ruta' as 'ruta' | 'hito', elemento: '', calificacion: 5, seguridad: 5, opinion: '' })

const columnasMias: Columna[] = [
  { clave: 'fecha', titulo: 'Fecha', tipo: 'fecha' }, { clave: 'tipo', titulo: 'Tipo' }, { clave: 'elemento', titulo: 'Ruta u hito' },
  { clave: 'municipio', titulo: 'Municipio' }, { clave: 'calificacion', titulo: 'Calificación', tipo: 'numero' },
  { clave: 'seguridad', titulo: 'Seguridad', tipo: 'numero' }, { clave: 'opinion', titulo: 'Opinión' },
]
const claveHito = (h: Fila) => [h.estado, h.municipio, h.parroquia, h.hito].join('|')
const claveRuta = (r: Fila) => [r.estado, r.municipio, r.ruta].join('|')

async function cargar() {
  try {
    const [m, c] = await Promise.all([esVisitante.value ? http.get('/a/mis-evaluaciones') : Promise.resolve({ data: [] }), http.get('/a/catalogos')])
    mias.value = m.data
    hitos.value = c.data.hitos
    rutas.value = c.data.rutas
  } catch (e) { avisar(mensajeError(e), 'error') }
}
onMounted(cargar)

async function evaluar() {
  const p = form.elemento.split('|')
  const cuerpo = form.tipo === 'ruta'
    ? { tipo: 'ruta', estado: p[0], municipio: p[1], nombre: p[2] }
    : { tipo: 'hito', estado: p[0], municipio: p[1], parroquia: p[2], nombre: p[3] }
  enviando.value = true
  try {
    avisar((await http.post('/a/evaluaciones', { ...cuerpo, calificacion: form.calificacion, seguridad: form.seguridad, opinion: form.opinion })).data.mensaje)
    Object.assign(form, { elemento: '', opinion: '', calificacion: 5, seguridad: 5 }); await cargar()
  } catch (e) { avisar(mensajeError(e), 'error') } finally { enviando.value = false }
}
async function eliminar(f: Fila) {
  if (!window.confirm('¿Eliminar esta evaluación?')) return
  try { avisar((await http.delete(`/a/evaluaciones/${f.codigo}`)).data.mensaje); await cargar() }
  catch (e) { avisar(mensajeError(e), 'error') }
}

// ---------------- CON-04 · valoraciones de una ruta
const rutaConsulta = ref('')
const valoraciones = ref<Fila[]>([])
const resumen = computed(() => valoraciones.value[0] ?? null)
const columnasCon04: Columna[] = [
  { clave: 'fechaemision', titulo: 'Fecha', tipo: 'fecha' }, { clave: 'visitante', titulo: 'Visitante' },
  { clave: 'paisorigen', titulo: 'País' }, { clave: 'calificacion', titulo: 'Calificación', tipo: 'numero' },
  { clave: 'indiceseguridad', titulo: 'Seguridad', tipo: 'numero' }, { clave: 'opinion', titulo: 'Opinión' },
  { clave: 'recorridoverificado', titulo: 'Verificado', tipo: 'logico' },
]
async function consultar() {
  if (!rutaConsulta.value) return
  const [estado, municipio, ruta] = rutaConsulta.value.split('|')
  try { valoraciones.value = (await http.get('/a/valoraciones-ruta', { params: { estado, municipio, ruta } })).data }
  catch (e) { avisar(mensajeError(e), 'error') }
}
</script>

<template>
  <div class="pila">
    <div v-if="esVisitante" class="kpis">
      <Kpi icono="estrella" tono="azul" :valor="numero(mias.length)" etiqueta="Mis evaluaciones" />
      <Kpi icono="ruta" tono="verde" :valor="numero(mias.filter((m) => m.tipo === 'ruta').length)" etiqueta="De rutas" />
      <Kpi icono="hito" tono="naranja" :valor="numero(mias.filter((m) => m.tipo === 'hito').length)" etiqueta="De hitos" />
    </div>

    <section v-if="esVisitante" class="tarjeta">
      <h2>Evaluar una ruta o un hito</h2>
      <small class="sub">RR-A-09: solo puedes evaluar una ruta que completaste o un hito que visitaste; si no, la base lo rechaza.</small>
      <form class="pila mt" @submit.prevent="evaluar">
        <div class="fila-campos">
          <div class="campo"><label>Tipo</label><select v-model="form.tipo" @change="form.elemento = ''"><option value="ruta">Ruta</option><option value="hito">Hito</option></select></div>
          <div class="campo crece"><label>{{ form.tipo === 'ruta' ? 'Ruta' : 'Hito' }} <span class="req">*</span></label>
            <select v-model="form.elemento" required>
              <option value="" disabled>Elige una opción</option>
              <template v-if="form.tipo === 'ruta'"><option v-for="r in rutas" :key="claveRuta(r)" :value="claveRuta(r)">{{ r.ruta }} · {{ r.municipio }}, {{ r.estado }}</option></template>
              <template v-else><option v-for="h in hitos" :key="claveHito(h)" :value="claveHito(h)">{{ h.hito }} · {{ h.municipio }}, {{ h.estado }}</option></template>
            </select></div>
        </div>
        <div class="fila-campos">
          <div class="campo"><label>Calificación (1 a 5)</label><input v-model.number="form.calificacion" type="number" min="1" max="5" required /></div>
          <div class="campo"><label>Seguridad percibida (1 a 5)</label><input v-model.number="form.seguridad" type="number" min="1" max="5" required /></div>
        </div>
        <div class="campo"><label>Opinión <span class="req">*</span></label><textarea v-model="form.opinion" required rows="3" /></div>
        <div class="fila"><button class="boton derecha" :disabled="enviando"><Icono nombre="estrella" :tam="15" />Publicar evaluación</button></div>
      </form>
    </section>

    <section v-if="esVisitante" class="tarjeta">
      <h2>Mis evaluaciones</h2>
      <TablaDatos :filas="mias" :columnas="columnasMias">
        <template #acciones="{ fila }">
          <button class="boton peligro mini" title="Eliminar" @click="eliminar(fila)"><Icono nombre="borrar" :tam="13" /></button>
        </template>
      </TablaDatos>
    </section>

    <section class="tarjeta">
      <h2>Valoraciones de una ruta (CON-04)</h2>
      <small class="sub">Calificaciones, observaciones de seguridad y comentarios de los visitantes sobre una ruta.</small>
      <div class="fila inicio">
        <div class="campo crece"><label>Ruta</label>
          <select v-model="rutaConsulta" @change="consultar"><option value="" disabled>Elige una ruta</option><option v-for="r in rutas" :key="claveRuta(r)" :value="claveRuta(r)">{{ r.ruta }} · {{ r.municipio }}, {{ r.estado }}</option></select></div>
      </div>
      <p v-if="resumen" class="aviso info mt"><Icono nombre="estrella" :tam="15" />
        <span>Promedio de la ruta: <b>{{ resumen.promedioruta ?? '—' }}</b> · seguridad <b>{{ resumen.seguridadruta ?? '—' }}</b> · {{ valoraciones.length }} evaluaciones.</span></p>
      <p v-else-if="rutaConsulta" class="tenue mt">Esta ruta todavía no tiene evaluaciones.</p>
      <TablaDatos v-if="valoraciones.length" class="mt" :filas="valoraciones" :columnas="columnasCon04" />
    </section>
  </div>
</template>

<style scoped>
.kpis { display: grid; grid-template-columns: repeat(auto-fit, minmax(190px, 1fr)); gap: 12px; }
.inicio { gap: 12px; align-items: flex-end; margin-top: 12px; }
.crece { flex: 1; }
.mt { margin-top: 12px; }
</style>
