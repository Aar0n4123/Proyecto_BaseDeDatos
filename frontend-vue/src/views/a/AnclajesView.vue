<script setup lang="ts">
// Módulo A · M-28 · Anclajes de realidad aumentada de un hito (REQ-A-07)
// CRUD del administrador sobre ANCLAJE_RA. El número de anclaje lo asigna el trigger
// trg_anclaje_numero (correlativo por hito, 04a) y los rangos (azimut, inclinación, rotación,
// escala, radio) los validan los CHECK del 01. La lectura por cercanía es CON-05 (M-13), que
// aquí se puede previsualizar con la misma vista de cámara · Autoría: Stephany Trias
import { computed, onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { numero } from '@/lib/formato'
import type { Columna } from '@/config/reportes'
import TablaDatos from '@/components/TablaDatos.vue'
import Modal from '@/components/Modal.vue'
import Icono from '@/components/Icono.vue'
import Kpi from '@/components/Kpi.vue'
import VistaCamaraRA from './VistaCamaraRA.vue'

type Fila = Record<string, any>
const hitos = ref<Fila[]>([])
const filtroEstado = ref('')
const hitoSel = ref('')
const anclajes = ref<Fila[]>([])
const cargando = ref(false)

const claveHito = (h: Fila) => [h.estado, h.municipio, h.parroquia, h.hito].join('|')
const estados = computed(() => [...new Set(hitos.value.map((h) => h.estado))].sort())
const hitosFiltrados = computed(() => hitos.value.filter((h) => !filtroEstado.value || h.estado === filtroEstado.value))
const hito = computed(() => hitos.value.find((h) => claveHito(h) === hitoSel.value) ?? null)

const columnas: Columna[] = [
  { clave: 'numero', titulo: 'N.º', tipo: 'numero' }, { clave: 'recurso', titulo: 'Recurso 3D (IdRecurso3D)' },
  { clave: 'radio', titulo: 'Radio activación (m)', tipo: 'numero' }, { clave: 'escala', titulo: 'Escala', tipo: 'numero' },
  { clave: 'azimut', titulo: 'Azimut (°)', tipo: 'numero' }, { clave: 'inclinacion', titulo: 'Inclinación (°)', tipo: 'numero' },
  { clave: 'rotacion', titulo: 'Rotación (°)', tipo: 'numero' }, { clave: 'altitud', titulo: 'Altitud suelo (m)', tipo: 'numero' },
  { clave: 'latitud', titulo: 'Latitud' }, { clave: 'longitud', titulo: 'Longitud' },
]

onMounted(async () => {
  try {
    hitos.value = (await http.get('/a/catalogos')).data.hitos
    const plaza = hitos.value.find((h) => String(h.hito).startsWith('Plaza Bolívar de Caracas'))
    if (plaza) { filtroEstado.value = plaza.estado; hitoSel.value = claveHito(plaza); await cargar() }
  } catch (e) { avisar(mensajeError(e), 'error') }
})

async function cargar() {
  if (!hito.value) { anclajes.value = []; return }
  const h = hito.value
  cargando.value = true
  try { anclajes.value = (await http.get('/a/anclajes', { params: { estado: h.estado, municipio: h.municipio, parroquia: h.parroquia, hito: h.hito } })).data }
  catch (e) { avisar(mensajeError(e), 'error') } finally { cargando.value = false }
}

// ---------------- Formulario
const modal = ref<'nuevo' | 'editar' | null>(null)
const guardando = ref(false)
const form = reactive({ numero: null as number | null, recurso: '', radio: 15, escala: 1, latitud: 0, longitud: 0, altitud: 0,
  azimut: 0, inclinacion: 0, rotacion: 0 })
function nuevo() {
  const h = hito.value!
  Object.assign(form, { numero: null, recurso: '', radio: 15, escala: 1, latitud: Number(h.latitud), longitud: Number(h.longitud),
    altitud: Number(h.elevacion), azimut: 0, inclinacion: 0, rotacion: 0 })
  modal.value = 'nuevo'
}
function editar(a: Fila) {
  Object.assign(form, { numero: Number(a.numero), recurso: a.recurso, radio: Number(a.radio), escala: Number(a.escala),
    latitud: Number(a.latitud), longitud: Number(a.longitud), altitud: Number(a.altitud), azimut: Number(a.azimut),
    inclinacion: Number(a.inclinacion), rotacion: Number(a.rotacion) })
  modal.value = 'editar'
}
async function guardar() {
  const h = hito.value!
  const cuerpo = { ...form, estado: h.estado, municipio: h.municipio, parroquia: h.parroquia, hito: h.hito }
  guardando.value = true
  try {
    const r = modal.value === 'nuevo' ? await http.post('/a/anclajes', cuerpo) : await http.put('/a/anclajes', cuerpo)
    avisar(r.data.mensaje); modal.value = null; await cargar()
  } catch (e) { avisar(mensajeError(e), 'error') } finally { guardando.value = false }
}
async function eliminar(a: Fila) {
  const h = hito.value!
  if (!window.confirm(`¿Eliminar el anclaje n.º ${a.numero} (${a.recurso})?`)) return
  try {
    avisar((await http.delete('/a/anclajes', { params: { estado: h.estado, municipio: h.municipio, parroquia: h.parroquia, hito: h.hito, numero: a.numero } })).data.mensaje)
    await cargar()
  } catch (e) { avisar(mensajeError(e), 'error') }
}

// ---------------- Previsualización en la vista de cámara (M-13), parado en el hito
const camara = ref(false)
function haversine(lat1: number, lon1: number, lat2: number, lon2: number) {
  const r = (g: number) => (g * Math.PI) / 180
  const a = Math.sin(r(lat2 - lat1) / 2) ** 2 + Math.cos(r(lat1)) * Math.cos(r(lat2)) * Math.sin(r(lon2 - lon1) / 2) ** 2
  return 2 * 6371000 * Math.asin(Math.sqrt(a))
}
const recursosCamara = computed(() => {
  const h = hito.value
  if (!h) return []
  return anclajes.value.map((a) => {
    const d = haversine(Number(h.latitud), Number(h.longitud), Number(a.latitud), Number(a.longitud))
    return { nombrehito: h.hito, numeroanclaje: a.numero, idrecurso3d: a.recurso, distanciahorizontalm: d,
      diferenciaaltitudm: Number(a.altitud) - Number(h.elevacion), radioactivacionm: Number(a.radio), escala: a.escala,
      azimut: a.azimut, inclinacion: a.inclinacion, rotacion: a.rotacion, dentrodeactivacion: d <= Number(a.radio) }
  })
})
</script>

<template>
  <div class="pila">
    <div class="kpis">
      <Kpi icono="camara" tono="azul" :valor="numero(anclajes.length)" etiqueta="Anclajes de este hito" />
      <Kpi icono="ubicacion" tono="verde" :valor="anclajes.length ? `${Math.max(...anclajes.map((a) => Number(a.radio)))} m` : '—'" etiqueta="Radio de activación máximo" />
      <Kpi icono="hito" tono="naranja" :valor="numero(hitos.length)" etiqueta="Hitos" />
    </div>

    <section class="tarjeta">
      <h2>Hito</h2>
      <small class="sub">REQ-A-07 · cada anclaje ubica un recurso 3D (IdRecurso3D) con su posición, orientación y escala. La base guarda la referencia al archivo; el visor lo carga.</small>
      <div class="fila filtros">
        <div class="campo"><label>Estado</label>
          <select v-model="filtroEstado" @change="hitoSel = ''; anclajes = []"><option value="">Todos</option><option v-for="e in estados" :key="e">{{ e }}</option></select></div>
        <div class="campo crece"><label>Hito</label>
          <select v-model="hitoSel" @change="cargar"><option value="" disabled>Elige un hito</option>
            <option v-for="h in hitosFiltrados" :key="claveHito(h)" :value="claveHito(h)">{{ h.hito }} · {{ h.municipio }}, {{ h.estado }}</option></select></div>
      </div>
    </section>

    <section v-if="hito" class="tarjeta">
      <div class="fila entre">
        <div><h2>Anclajes de {{ hito.hito }}</h2><small class="sub">{{ hito.parroquia }}, {{ hito.municipio }}, {{ hito.estado }}</small></div>
        <div class="fila botones">
          <button class="boton secundario" :disabled="!anclajes.length" title="Ver los anclajes como los vería un visitante parado en el hito" @click="camara = true">
            <Icono nombre="camara" :tam="15" />Previsualizar (M-13)</button>
          <button class="boton" @click="nuevo"><Icono nombre="mas" :tam="15" />Nuevo anclaje</button>
        </div>
      </div>
      <p v-if="cargando" class="tenue">Cargando…</p>
      <TablaDatos v-else-if="anclajes.length" :filas="anclajes" :columnas="columnas" titulo="Anclajes">
        <template #acciones="{ fila }">
          <div class="fila acciones">
            <button class="boton secundario mini" title="Editar" @click="editar(fila)"><Icono nombre="editar" :tam="13" /></button>
            <button class="boton peligro mini" title="Eliminar" @click="eliminar(fila)"><Icono nombre="borrar" :tam="13" /></button>
          </div>
        </template>
      </TablaDatos>
      <p v-else class="tenue">Este hito todavía no tiene anclajes de realidad aumentada.</p>
    </section>
  </div>

  <VistaCamaraRA v-if="camara && hito" :hito="hito.hito" :ubicacion="`${hito.parroquia}, ${hito.municipio}, ${hito.estado} · previsualización`"
                 :recursos="recursosCamara" :radio="Math.max(50, ...recursosCamara.map((r) => Math.ceil(r.distanciahorizontalm)))" @cerrar="camara = false" />

  <Modal v-if="modal && hito" :titulo="modal === 'nuevo' ? 'Nuevo anclaje' : `Editar anclaje n.º ${form.numero}`" :subtitulo="`REQ-A-07 · ${hito.hito}`" :ancho="680" @cerrar="modal = null">
    <form id="form-anclaje" class="pila" @submit.prevent="guardar">
      <div class="campo"><label>Recurso 3D (IdRecurso3D) <span class="req">*</span></label>
        <input v-model="form.recurso" required maxlength="120" placeholder="modelos/estatua_ecuestre.glb" />
        <span class="ayuda">{{ modal === 'nuevo' ? 'El número de anclaje lo asigna la base (trigger correlativo por hito).' : 'Ruta o identificador del archivo .glb que carga el visor.' }}</span></div>
      <div class="fila-campos">
        <div class="campo"><label>Radio de activación (m) <span class="req">*</span></label><input v-model.number="form.radio" type="number" step="0.01" min="0.01" required /></div>
        <div class="campo"><label>Escala <span class="req">*</span></label><input v-model.number="form.escala" type="number" step="0.01" min="0.01" required /></div>
      </div>
      <div class="fila-campos">
        <div class="campo"><label>Azimut (0 a 359,99°) <span class="req">*</span></label><input v-model.number="form.azimut" type="number" step="0.01" min="0" max="359.99" required />
          <span class="ayuda">Hacia dónde mira: 0 = norte, 90 = este.</span></div>
        <div class="campo"><label>Inclinación (−90 a 90°) <span class="req">*</span></label><input v-model.number="form.inclinacion" type="number" step="0.01" min="-90" max="90" required /></div>
        <div class="campo"><label>Rotación (−180 a 180°) <span class="req">*</span></label><input v-model.number="form.rotacion" type="number" step="0.01" min="-180" max="180" required /></div>
      </div>
      <div class="fila-campos">
        <div class="campo"><label>Latitud <span class="req">*</span></label><input v-model.number="form.latitud" type="number" step="0.000001" min="-90" max="90" required /></div>
        <div class="campo"><label>Longitud <span class="req">*</span></label><input v-model.number="form.longitud" type="number" step="0.000001" min="-180" max="180" required /></div>
        <div class="campo"><label>Altitud del suelo (m) <span class="req">*</span></label><input v-model.number="form.altitud" type="number" step="0.01" min="0" required /></div>
      </div>
      <span class="ayuda">La posición inicial es la del hito; muévela unos metros para ubicar el recurso.</span>
    </form>
    <template #pie>
      <button class="boton secundario" @click="modal = null">Cancelar</button>
      <button class="boton" form="form-anclaje" :disabled="guardando"><Icono nombre="check" :tam="15" />{{ guardando ? 'Guardando…' : 'Guardar' }}</button>
    </template>
  </Modal>
</template>

<style scoped>
.kpis { display: grid; grid-template-columns: repeat(auto-fit, minmax(190px, 1fr)); gap: 12px; }
.filtros { gap: 12px; margin-top: 12px; flex-wrap: wrap; align-items: flex-end; }
.crece { flex: 1; min-width: 260px; }
.botones { gap: 8px; }
.acciones { gap: 6px; justify-content: flex-end; }
h2 { margin: 0; }
</style>
