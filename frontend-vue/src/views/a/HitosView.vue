<script setup lang="ts">
// Módulo A · Hitos: exploración, ficha integral (CON-01), realidad aumentada (CON-05)
// y CRUD de hitos (REQ-A-03, solo administrador) · Autoría: Stephany Trias
import { computed, onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { avisar } from '@/stores/ui'
import { capital, numero } from '@/lib/formato'
import type { Columna } from '@/config/reportes'
import TablaDatos from '@/components/TablaDatos.vue'
import Modal from '@/components/Modal.vue'
import Icono from '@/components/Icono.vue'
import Kpi from '@/components/Kpi.vue'
import VistaCamaraRA from './VistaCamaraRA.vue'

type Fila = Record<string, any>
const ESTADOS_OPERATIVOS = ['disponible', 'en restauración', 'clausurado temporalmente', 'cerrado permanentemente']
const esAdmin = computed(() => sesion.usuario?.tipoActor === 'admin')

const hitos = ref<Fila[]>([])
const parroquias = ref<Fila[]>([])
const categorias = ref<string[]>([])
const DIAS = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo']
const filtroEstado = ref('')
const filtroOperativo = ref('')
const cargando = ref(true)

const columnas: Columna[] = [
  { clave: 'hito', titulo: 'Hito' }, { clave: 'estado', titulo: 'Estado' }, { clave: 'municipio', titulo: 'Municipio' },
  { clave: 'parroquia', titulo: 'Parroquia' }, { clave: 'categorias', titulo: 'Categorías' },
  { clave: 'estadooperativo', titulo: 'Estado operativo' }, { clave: 'libreacceso', titulo: 'Libre acceso', tipo: 'logico' },
  { clave: 'elevacion', titulo: 'Elevación (m)', tipo: 'numero' },
]

async function cargar() {
  cargando.value = true
  try {
    const [h, c] = await Promise.all([http.get('/a/hitos'), http.get('/a/catalogos')])
    hitos.value = h.data
    parroquias.value = c.data.parroquias
    categorias.value = c.data.categorias ?? []
  } catch (e) { avisar(mensajeError(e), 'error') } finally { cargando.value = false }
}
onMounted(cargar)

const estados = computed(() => [...new Set(hitos.value.map((h) => h.estado))].sort())
const filas = computed(() => hitos.value.filter((h) => (!filtroEstado.value || h.estado === filtroEstado.value)
  && (!filtroOperativo.value || h.estadooperativo === filtroOperativo.value)))
const cuenta = (eo: string) => hitos.value.filter((h) => h.estadooperativo === eo).length

// ---------------- Ficha integral (CON-01) y realidad aumentada cercana (CON-05)
const ficha = ref<Fila | null>(null)
const ra = ref<Fila[]>([])
const radio = ref(500)
const buscado = ref<number | null>(null)
const camara = ref(false)
const params = (h: Fila) => ({ estado: h.estado, municipio: h.municipio, parroquia: h.parroquia, hito: h.hito })

async function verFicha(h: Fila) {
  try {
    const r = await http.get('/a/hitos/ficha', { params: params(h) })
    ficha.value = { ...h, ...(r.data[0] ?? {}) }
    buscado.value = null
    await buscarRA()
  } catch (e) { avisar(mensajeError(e), 'error') }
}
async function buscarRA() {
  if (!ficha.value) return
  try {
    ra.value = (await http.get('/a/ra-cercanos', { params: {
      latitud: ficha.value.latitud, longitud: ficha.value.longitud, elevacion: ficha.value.elevacion, radio: radio.value } })).data
    buscado.value = radio.value
  } catch (e) { avisar(mensajeError(e), 'error') }
}
const columnasRA: Columna[] = [
  { clave: 'nombrehito', titulo: 'Hito' }, { clave: 'numeroanclaje', titulo: 'Anclaje', tipo: 'numero' },
  { clave: 'idrecurso3d', titulo: 'Recurso 3D' }, { clave: 'distanciahorizontalm', titulo: 'Distancia (m)', tipo: 'numero' },
  { clave: 'diferenciaaltitudm', titulo: 'Dif. altitud (m)', tipo: 'numero' }, { clave: 'azimut', titulo: 'Azimut', tipo: 'numero' },
  { clave: 'inclinacion', titulo: 'Inclinación', tipo: 'numero' }, { clave: 'rotacion', titulo: 'Rotación', tipo: 'numero' },
  { clave: 'escala', titulo: 'Escala', tipo: 'numero' }, { clave: 'dentrodeactivacion', titulo: 'Se activa', tipo: 'logico' },
]

// ---------------- CRUD (solo administrador)
const modal = ref<'nuevo' | 'editar' | null>(null)
const guardando = ref(false)
const vacio = () => ({ estado: '', municipio: '', parroquia: '', hito: '', descripcion: '', estadoOperativo: 'disponible',
  libreAcceso: true, latitud: 10.5, longitud: -66.9, elevacion: 900, alturaEnEstructura: null as number | null,
  categorias: [] as string[], dias: [] as string[], horaApertura: '08:00', horaCierre: '17:00' })
const form = reactive(vacio())
const municipios = computed(() => [...new Set(parroquias.value.filter((p) => p.estado === form.estado).map((p) => p.municipio))])
const parroquiasDe = computed(() => parroquias.value.filter((p) => p.estado === form.estado && p.municipio === form.municipio).map((p) => p.parroquia))
const estadosTerritorio = computed(() => [...new Set(parroquias.value.map((p) => p.estado))])

function nuevo() { Object.assign(form, vacio()); modal.value = 'nuevo' }
function editar(h: Fila) {
  Object.assign(form, { estado: h.estado, municipio: h.municipio, parroquia: h.parroquia, hito: h.hito, descripcion: h.descripcion,
    estadoOperativo: h.estadooperativo, libreAcceso: h.libreacceso, latitud: Number(h.latitud), longitud: Number(h.longitud),
    elevacion: Number(h.elevacion), alturaEnEstructura: h.alturaenestructura != null ? Number(h.alturaenestructura) : null,
    categorias: String(h.categorias ?? '').split(',').map((x) => x.trim()).filter(Boolean),
    dias: String(h.dias ?? '').split(',').filter(Boolean),
    horaApertura: String(h.horaapertura ?? '08:00').slice(0, 5), horaCierre: String(h.horacierre ?? '17:00').slice(0, 5) })
  modal.value = 'editar'
}
async function guardar() {
  if (!form.categorias.length) { avisar('RR-A-03: elige al menos una categoría.', 'error'); return }
  if (!form.libreAcceso && !form.dias.length) { avisar('RR-A-05: si no es de libre acceso, marca los días de visita.', 'error'); return }
  guardando.value = true
  try {
    const r = modal.value === 'nuevo' ? await http.post('/a/hitos', form) : await http.put('/a/hitos', form)
    avisar(r.data.mensaje); modal.value = null; await cargar()
  } catch (e) { avisar(mensajeError(e), 'error') } finally { guardando.value = false }
}
async function eliminar(h: Fila) {
  if (!window.confirm(`¿Eliminar el hito «${h.hito}»? Solo se puede si no tiene visitas, evaluaciones ni credenciales.`)) return
  try { avisar((await http.delete('/a/hitos', { params: params(h) })).data.mensaje); await cargar() }
  catch (e) { avisar(mensajeError(e), 'error') }
}
</script>

<template>
  <div class="pila">
    <div class="kpis">
      <Kpi icono="hito" tono="azul" :valor="numero(hitos.length)" etiqueta="Hitos registrados" />
      <Kpi icono="check" tono="verde" :valor="numero(cuenta('disponible'))" etiqueta="Disponibles" />
      <Kpi icono="editar" tono="naranja" :valor="numero(cuenta('en restauración'))" etiqueta="En restauración" />
      <Kpi icono="candado" tono="oro" :valor="numero(cuenta('clausurado temporalmente') + cuenta('cerrado permanentemente'))" etiqueta="Clausurados o cerrados" />
    </div>

    <section class="tarjeta">
      <div class="fila entre">
        <div><h2>Hitos turísticos, culturales y naturales</h2>
          <small class="sub">REQ-A-03 · haz clic en «Ficha» para ver la ficha integral (CON-01) y los modelos 3D cercanos (CON-05).</small></div>
        <button v-if="esAdmin" class="boton" @click="nuevo"><Icono nombre="mas" :tam="15" />Nuevo hito</button>
      </div>
      <div class="fila filtros">
        <div class="campo"><label>Estado</label><select v-model="filtroEstado"><option value="">Todos</option><option v-for="e in estados" :key="e">{{ e }}</option></select></div>
        <div class="campo"><label>Estado operativo</label><select v-model="filtroOperativo"><option value="">Todos</option><option v-for="e in ESTADOS_OPERATIVOS" :key="e" :value="e">{{ capital(e) }}</option></select></div>
      </div>
      <p v-if="cargando" class="tenue">Cargando hitos…</p>
      <TablaDatos v-else :filas="filas" :columnas="columnas">
        <template #acciones="{ fila }">
          <div class="fila acciones">
            <button class="boton secundario mini" @click="verFicha(fila)"><Icono nombre="ojo" :tam="13" />Ficha</button>
            <template v-if="esAdmin">
              <button class="boton secundario mini" title="Editar" @click="editar(fila)"><Icono nombre="editar" :tam="13" /></button>
              <button class="boton peligro mini" title="Eliminar" @click="eliminar(fila)"><Icono nombre="borrar" :tam="13" /></button>
            </template>
          </div>
        </template>
      </TablaDatos>
    </section>
  </div>

  <VistaCamaraRA v-if="camara && ficha" :hito="ficha.hito" :ubicacion="`${ficha.parroquia}, ${ficha.municipio}, ${ficha.estado}`"
                 :recursos="ra" :radio="buscado ?? radio" @cerrar="camara = false" />

  <Modal v-if="ficha" :titulo="ficha.hito" :subtitulo="`CON-01 · ${ficha.parroquia}, ${ficha.municipio}, ${ficha.estado}`" :ancho="860" @cerrar="ficha = null; camara = false">
    <div class="pila">
      <p>{{ ficha.descripcion }}</p>
      <div class="rejilla">
        <div><b>Estado operativo</b><span>{{ capital(ficha.estadooperativo) }}</span></div>
        <div><b>Acceso</b><span>{{ ficha.libreacceso ? 'Libre' : 'Con horario o pago' }}</span></div>
        <div><b>Ubicación</b><span>{{ ficha.latitud }}, {{ ficha.longitud }} · {{ ficha.elevacion }} m s. n. m.</span></div>
        <div><b>Categorías</b><span>{{ ficha.categorias || '—' }}</span></div>
        <div><b>Horarios de visita</b><span>{{ ficha.horariosvisita || 'Libre acceso' }}</span></div>
        <div><b>Eventos programados</b><span>{{ ficha.eventosprogramados || 'Ninguno' }}</span></div>
        <div class="ancho"><b>Rutas que lo incluyen</b><span>{{ ficha.rutasincluidas || 'Ninguna ruta lo incluye todavía' }}</span></div>
      </div>
      <h3>Realidad aumentada cerca de este hito (CON-05)</h3>
      <div class="fila">
        <div class="campo"><label>Radio de búsqueda (m)</label><input v-model.number="radio" type="number" min="10" step="50" /></div>
        <button class="boton secundario" @click="buscarRA"><Icono nombre="buscar" :tam="14" />Buscar modelos 3D</button>
        <button class="boton" :disabled="!ra.length" :title="ra.length ? 'M-13 · vista de cámara' : 'Primero busca modelos 3D cercanos'" @click="camara = true">
          <Icono nombre="camara" :tam="15" />Abrir vista de cámara (M-13)</button>
      </div>
      <small class="tenue">La distancia se calcula con la fórmula de Haversine sobre latitud y longitud (sin extensiones espaciales).</small>
      <p v-if="buscado !== null && ra.length" class="aviso info"><Icono nombre="camara" :tam="15" /><span>Se encontraron <b>{{ ra.length }}</b> modelos 3D a menos de {{ buscado }} m de este hito.</span></p>
      <p v-else-if="buscado !== null" class="aviso info"><Icono nombre="info" :tam="15" /><span>No hay modelos 3D a menos de {{ buscado }} m de este hito. Prueba con un radio mayor (por ejemplo 5000 m) o con otro hito, como la Plaza Bolívar de Caracas.</span></p>
      <TablaDatos v-if="ra.length" :filas="ra" :columnas="columnasRA" />
    </div>
  </Modal>

  <Modal v-if="modal" :titulo="modal === 'nuevo' ? 'Nuevo hito' : `Editar ${form.hito}`" subtitulo="REQ-A-03 · solo el administrador" :ancho="680" @cerrar="modal = null">
    <form id="form-hito" class="pila" @submit.prevent="guardar">
      <div class="fila-campos">
        <div class="campo"><label>Estado <span class="req">*</span></label>
          <select v-model="form.estado" required :disabled="modal === 'editar'" @change="form.municipio = ''; form.parroquia = ''"><option v-for="e in estadosTerritorio" :key="e">{{ e }}</option></select></div>
        <div class="campo"><label>Municipio <span class="req">*</span></label>
          <select v-model="form.municipio" required :disabled="modal === 'editar'" @change="form.parroquia = ''"><option v-for="m in municipios" :key="m">{{ m }}</option></select></div>
        <div class="campo"><label>Parroquia <span class="req">*</span></label>
          <select v-model="form.parroquia" required :disabled="modal === 'editar'"><option v-for="p in parroquiasDe" :key="p">{{ p }}</option></select></div>
      </div>
      <div class="campo"><label>Nombre del hito <span class="req">*</span></label><input v-model="form.hito" required maxlength="120" :disabled="modal === 'editar'" />
        <span class="ayuda">No se repite dentro de la misma parroquia (clave del hito).</span></div>
      <div class="campo"><label>Descripción <span class="req">*</span></label><textarea v-model="form.descripcion" required rows="3" /></div>
      <div class="fila-campos">
        <div class="campo"><label>Estado operativo</label><select v-model="form.estadoOperativo"><option v-for="e in ESTADOS_OPERATIVOS" :key="e" :value="e">{{ capital(e) }}</option></select></div>
        <div class="campo"><label>Libre acceso</label><select v-model="form.libreAcceso"><option :value="true">Sí</option><option :value="false">No</option></select></div>
      </div>
      <div class="campo"><label>Categorías <span class="req">*</span></label>
        <div class="casillas"><label v-for="c in categorias" :key="c" class="casilla"><input v-model="form.categorias" type="checkbox" :value="c" />{{ c }}</label></div>
        <span class="ayuda">RR-A-03: todo hito pertenece al menos a una categoría.</span></div>
      <template v-if="!form.libreAcceso">
        <div class="campo"><label>Días de visita <span class="req">*</span></label>
          <div class="casillas"><label v-for="d in DIAS" :key="d" class="casilla"><input v-model="form.dias" type="checkbox" :value="d" />{{ capital(d) }}</label></div>
          <span class="ayuda">RR-A-05: si no es de libre acceso, necesita horario de visita.</span></div>
        <div class="fila-campos">
          <div class="campo"><label>Abre</label><input v-model="form.horaApertura" type="time" required /></div>
          <div class="campo"><label>Cierra</label><input v-model="form.horaCierre" type="time" required /></div>
        </div>
      </template>
      <div class="fila-campos">
        <div class="campo"><label>Latitud <span class="req">*</span></label><input v-model.number="form.latitud" type="number" step="0.000001" min="-90" max="90" required /></div>
        <div class="campo"><label>Longitud <span class="req">*</span></label><input v-model.number="form.longitud" type="number" step="0.000001" min="-180" max="180" required /></div>
        <div class="campo"><label>Elevación (m) <span class="req">*</span></label><input v-model.number="form.elevacion" type="number" step="0.01" min="0" required /></div>
        <div class="campo"><label>Altura en estructura (m)</label><input v-model.number="form.alturaEnEstructura" type="number" step="0.01" min="0" /></div>
      </div>
    </form>
    <template #pie>
      <button class="boton secundario" @click="modal = null">Cancelar</button>
      <button class="boton" form="form-hito" :disabled="guardando"><Icono nombre="check" :tam="15" />{{ guardando ? 'Guardando…' : 'Guardar' }}</button>
    </template>
  </Modal>
</template>

<style scoped>
.kpis { display: grid; grid-template-columns: repeat(auto-fit, minmax(190px, 1fr)); gap: 12px; }
.filtros { gap: 12px; margin: 12px 0; flex-wrap: wrap; }
.acciones { gap: 6px; justify-content: flex-end; }
.rejilla { display: grid; grid-template-columns: repeat(2, 1fr); gap: 10px 18px; }
.rejilla div { display: flex; flex-direction: column; gap: 2px; font-size: 13px; }
.rejilla .ancho { grid-column: 1 / -1; }
.casillas { display: flex; flex-wrap: wrap; gap: 6px 14px; }
.casilla { display: flex; align-items: center; gap: 6px; font-size: 13px; font-weight: 400; text-transform: none; }
.rejilla b { font-size: 11px; text-transform: uppercase; letter-spacing: .04em; color: var(--tenue); }
</style>
