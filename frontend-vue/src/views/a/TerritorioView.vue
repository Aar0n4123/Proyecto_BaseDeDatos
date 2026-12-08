<script setup lang="ts">
// Módulo A · M-22 · División territorial: estados, municipios y parroquias (REQ-A-01 a REQ-A-03)
// CRUD del administrador. RR-A-01 y RR-A-02 (triggers diferidos de 04a) exigen que todo estado
// tenga municipio y todo municipio parroquia; ON UPDATE CASCADE propaga los nombres y
// ON DELETE RESTRICT protege los hitos, rutas y guías · Autoría: Stephany Trias
import { computed, onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { numero } from '@/lib/formato'
import type { Columna } from '@/config/reportes'
import TablaDatos from '@/components/TablaDatos.vue'
import Modal from '@/components/Modal.vue'
import Icono from '@/components/Icono.vue'
import Kpi from '@/components/Kpi.vue'

type Fila = Record<string, any>
type Nivel = 'estado' | 'municipio' | 'parroquia'

const datos = ref<Fila[]>([])
const estadoSel = ref('')
const municipioSel = ref('')
const cargando = ref(true)

async function cargar() {
  cargando.value = true
  try {
    datos.value = (await http.get('/a/territorio')).data
    if (estadoSel.value && !datos.value.some((d) => d.estado === estadoSel.value)) { estadoSel.value = ''; municipioSel.value = '' }
    if (municipioSel.value && !datos.value.some((d) => d.estado === estadoSel.value && d.municipio === municipioSel.value)) municipioSel.value = ''
    if (!estadoSel.value && datos.value.length) estadoSel.value = datos.value[0].estado
  } catch (e) { avisar(mensajeError(e), 'error') } finally { cargando.value = false }
}
onMounted(cargar)

const suma = (f: Fila[], c: string) => f.reduce((s, x) => s + Number(x[c] ?? 0), 0)

const estados = computed(() => {
  const m = new Map<string, Fila[]>()
  datos.value.forEach((d) => m.set(d.estado, [...(m.get(d.estado) ?? []), d]))
  return [...m].map(([estado, ps]) => ({
    estado, municipios: new Set(ps.map((p) => p.municipio)).size, parroquias: ps.length, hitos: suma(ps, 'hitos'),
  }))
})
const municipios = computed(() => {
  const m = new Map<string, Fila[]>()
  datos.value.filter((d) => d.estado === estadoSel.value).forEach((d) => m.set(d.municipio, [...(m.get(d.municipio) ?? []), d]))
  return [...m].map(([municipio, ps]) => ({
    estado: estadoSel.value, municipio, parroquias: ps.length, hitos: suma(ps, 'hitos'), rutas: Number(ps[0].rutasmunicipio ?? 0),
  }))
})
const parroquias = computed(() => datos.value.filter((d) => d.estado === estadoSel.value && d.municipio === municipioSel.value))

const colEstados: Columna[] = [
  { clave: 'estado', titulo: 'Estado' }, { clave: 'municipios', titulo: 'Municipios', tipo: 'numero' },
  { clave: 'parroquias', titulo: 'Parroquias', tipo: 'numero' }, { clave: 'hitos', titulo: 'Hitos', tipo: 'numero' },
]
const colMunicipios: Columna[] = [
  { clave: 'municipio', titulo: 'Municipio' }, { clave: 'parroquias', titulo: 'Parroquias', tipo: 'numero' },
  { clave: 'hitos', titulo: 'Hitos', tipo: 'numero' }, { clave: 'rutas', titulo: 'Rutas', tipo: 'numero' },
]
const colParroquias: Columna[] = [{ clave: 'parroquia', titulo: 'Parroquia' }, { clave: 'hitos', titulo: 'Hitos', tipo: 'numero' }]

function verEstado(f: Fila) { estadoSel.value = f.estado; municipioSel.value = '' }
function verMunicipio(f: Fila) { municipioSel.value = f.municipio }

// ---------------- Crear
const modalNuevo = ref<Nivel | null>(null)
const nuevo = reactive({ estado: '', municipio: '', parroquia: '' })
const guardando = ref(false)
function abrirNuevo(nivel: Nivel) {
  Object.assign(nuevo, {
    estado: nivel === 'estado' ? '' : estadoSel.value,
    municipio: nivel === 'parroquia' ? municipioSel.value : '',
    parroquia: '',
  })
  modalNuevo.value = nivel
}
async function crear() {
  guardando.value = true
  try {
    avisar((await http.post('/a/territorio', { nivel: modalNuevo.value, ...nuevo })).data.mensaje)
    const nivel = modalNuevo.value
    modalNuevo.value = null
    await cargar()
    if (nivel === 'estado') { estadoSel.value = nuevo.estado.trim(); municipioSel.value = nuevo.municipio.trim() }
    if (nivel === 'municipio') municipioSel.value = nuevo.municipio.trim()
  } catch (e) { avisar(mensajeError(e), 'error') } finally { guardando.value = false }
}

// ---------------- Renombrar (propagación de nombres)
const ren = reactive({ nivel: 'estado' as Nivel, estado: '', municipio: '', parroquia: '', actual: '', nuevo: '' })
const modalRen = ref(false)
function abrirRenombrar(nivel: Nivel, f: Fila) {
  Object.assign(ren, { nivel, estado: f.estado, municipio: f.municipio ?? '', parroquia: f.parroquia ?? '', actual: f[nivel], nuevo: f[nivel] })
  modalRen.value = true
}
async function renombrar() {
  guardando.value = true
  try {
    avisar((await http.put('/a/territorio', ren)).data.mensaje)
    modalRen.value = false
    if (ren.nivel === 'estado' && estadoSel.value === ren.actual) estadoSel.value = ren.nuevo.trim()
    if (ren.nivel === 'municipio' && municipioSel.value === ren.actual) municipioSel.value = ren.nuevo.trim()
    await cargar()
  } catch (e) { avisar(mensajeError(e), 'error') } finally { guardando.value = false }
}

// ---------------- Eliminar (regla de borrado)
async function eliminar(nivel: Nivel, f: Fila) {
  const nombre = f[nivel]
  const detalle = nivel === 'estado' ? 'Se borrarán también sus municipios y parroquias (ON DELETE CASCADE).'
    : nivel === 'municipio' ? 'Se borrarán también sus parroquias (ON DELETE CASCADE).' : ''
  if (!window.confirm(`¿Eliminar ${nivel === 'parroquia' ? 'la parroquia' : 'el ' + nivel} «${nombre}»? ${detalle}\n\nLa base lo impide si contiene hitos, rutas o guías, o si es el último ${nivel === 'parroquia' ? 'de su municipio' : nivel === 'municipio' ? 'de su estado' : ''}.`)) return
  try {
    avisar((await http.delete('/a/territorio', { params: { nivel, estado: f.estado, municipio: f.municipio, parroquia: f.parroquia } })).data.mensaje)
    await cargar()
  } catch (e) { avisar(mensajeError(e), 'error') }
}
</script>

<template>
  <div class="pila">
    <div class="kpis">
      <Kpi icono="ubicacion" tono="azul" :valor="numero(estados.length)" etiqueta="Estados" />
      <Kpi icono="institucion" tono="verde" :valor="numero(new Set(datos.map((d) => d.estado + '|' + d.municipio)).size)" etiqueta="Municipios" />
      <Kpi icono="visita" tono="naranja" :valor="numero(datos.length)" etiqueta="Parroquias" />
      <Kpi icono="hito" tono="oro" :valor="numero(suma(datos, 'hitos'))" etiqueta="Hitos ubicados" />
    </div>

    <p class="aviso info"><Icono nombre="info" :tam="15" />
      <span><b>Reglas de la base (04a):</b> todo estado tiene al menos un municipio (RR-A-01) y todo municipio al menos una parroquia (RR-A-02),
        por eso se crean juntos. Al renombrar, el nombre nuevo se propaga solo a hitos, rutas y demás tablas (ON UPDATE CASCADE).
        No se puede borrar un territorio que tenga hitos, rutas o guías (ON DELETE RESTRICT).</span></p>

    <div class="tres">
      <section class="tarjeta">
        <div class="fila entre"><h2>Estados</h2>
          <button class="boton mini" @click="abrirNuevo('estado')"><Icono nombre="mas" :tam="14" />Nuevo estado</button></div>
        <p v-if="cargando" class="tenue">Cargando…</p>
        <TablaDatos v-else :filas="estados" :columnas="colEstados" :por-pagina="8" titulo="Estados" :resaltar="(f) => f.estado === estadoSel">
          <template #acciones="{ fila }">
            <div class="fila acciones">
              <button class="boton secundario mini" title="Ver sus municipios" @click="verEstado(fila)"><Icono nombre="chevron-der" :tam="13" /></button>
              <button class="boton secundario mini" title="Renombrar" @click="abrirRenombrar('estado', fila)"><Icono nombre="editar" :tam="13" /></button>
              <button class="boton peligro mini" title="Eliminar" @click="eliminar('estado', fila)"><Icono nombre="borrar" :tam="13" /></button>
            </div>
          </template>
        </TablaDatos>
      </section>

      <section class="tarjeta">
        <div class="fila entre"><div><h2>Municipios</h2><small class="sub">{{ estadoSel || 'Elige un estado' }}</small></div>
          <button class="boton mini" :disabled="!estadoSel" @click="abrirNuevo('municipio')"><Icono nombre="mas" :tam="14" />Nuevo municipio</button></div>
        <TablaDatos v-if="estadoSel" :filas="municipios" :columnas="colMunicipios" :por-pagina="8" titulo="Municipios" :resaltar="(f) => f.municipio === municipioSel">
          <template #acciones="{ fila }">
            <div class="fila acciones">
              <button class="boton secundario mini" title="Ver sus parroquias" @click="verMunicipio(fila)"><Icono nombre="chevron-der" :tam="13" /></button>
              <button class="boton secundario mini" title="Renombrar" @click="abrirRenombrar('municipio', fila)"><Icono nombre="editar" :tam="13" /></button>
              <button class="boton peligro mini" title="Eliminar" @click="eliminar('municipio', fila)"><Icono nombre="borrar" :tam="13" /></button>
            </div>
          </template>
        </TablaDatos>
        <p v-else class="tenue">Toca <Icono nombre="chevron-der" :tam="12" /> en un estado para ver sus municipios.</p>
      </section>

      <section class="tarjeta">
        <div class="fila entre"><div><h2>Parroquias</h2><small class="sub">{{ municipioSel ? `${municipioSel}, ${estadoSel}` : 'Elige un municipio' }}</small></div>
          <button class="boton mini" :disabled="!municipioSel" @click="abrirNuevo('parroquia')"><Icono nombre="mas" :tam="14" />Nueva parroquia</button></div>
        <TablaDatos v-if="municipioSel" :filas="parroquias" :columnas="colParroquias" :por-pagina="8" titulo="Parroquias">
          <template #acciones="{ fila }">
            <div class="fila acciones">
              <button class="boton secundario mini" title="Renombrar" @click="abrirRenombrar('parroquia', fila)"><Icono nombre="editar" :tam="13" /></button>
              <button class="boton peligro mini" title="Eliminar" @click="eliminar('parroquia', fila)"><Icono nombre="borrar" :tam="13" /></button>
            </div>
          </template>
        </TablaDatos>
        <p v-else class="tenue">Toca <Icono nombre="chevron-der" :tam="12" /> en un municipio para ver sus parroquias.</p>
      </section>
    </div>
  </div>

  <Modal v-if="modalNuevo" :titulo="modalNuevo === 'estado' ? 'Nuevo estado' : modalNuevo === 'municipio' ? 'Nuevo municipio' : 'Nueva parroquia'"
         subtitulo="REQ-A-01 a REQ-A-03 · solo el administrador" @cerrar="modalNuevo = null">
    <form id="form-territorio" class="pila" @submit.prevent="crear">
      <div class="campo"><label>Estado <span class="req">*</span></label>
        <input v-model="nuevo.estado" required maxlength="80" :disabled="modalNuevo !== 'estado'" /></div>
      <div class="campo"><label>{{ modalNuevo === 'estado' ? 'Primer municipio' : 'Municipio' }} <span class="req">*</span></label>
        <input v-model="nuevo.municipio" required maxlength="80" :disabled="modalNuevo === 'parroquia'" />
        <span v-if="modalNuevo === 'estado'" class="ayuda">RR-A-01: un estado no puede quedar sin municipios.</span></div>
      <div class="campo"><label>{{ modalNuevo === 'parroquia' ? 'Parroquia' : 'Primera parroquia' }} <span class="req">*</span></label>
        <input v-model="nuevo.parroquia" required maxlength="80" />
        <span v-if="modalNuevo !== 'parroquia'" class="ayuda">RR-A-02: un municipio no puede quedar sin parroquias.</span></div>
    </form>
    <template #pie>
      <button class="boton secundario" @click="modalNuevo = null">Cancelar</button>
      <button class="boton" form="form-territorio" :disabled="guardando"><Icono nombre="check" :tam="15" />{{ guardando ? 'Guardando…' : 'Guardar' }}</button>
    </template>
  </Modal>

  <Modal v-if="modalRen" :titulo="`Renombrar ${ren.nivel}`" :subtitulo="ren.actual" @cerrar="modalRen = false">
    <form id="form-renombrar" class="pila" @submit.prevent="renombrar">
      <div class="campo"><label>Nombre nuevo <span class="req">*</span></label><input v-model="ren.nuevo" required maxlength="80" />
        <span class="ayuda">ON UPDATE CASCADE: el nombre nuevo se propaga a todo lo que depende de él (municipios, parroquias, hitos, rutas…).</span></div>
    </form>
    <template #pie>
      <button class="boton secundario" @click="modalRen = false">Cancelar</button>
      <button class="boton" form="form-renombrar" :disabled="guardando || !ren.nuevo.trim() || ren.nuevo.trim() === ren.actual">
        <Icono nombre="check" :tam="15" />{{ guardando ? 'Guardando…' : 'Renombrar' }}</button>
    </template>
  </Modal>
</template>

<style scoped>
.kpis { display: grid; grid-template-columns: repeat(auto-fit, minmax(190px, 1fr)); gap: 12px; }
.tres { display: grid; grid-template-columns: repeat(auto-fit, minmax(380px, 1fr)); gap: 16px; align-items: start; }
.acciones { gap: 6px; justify-content: flex-end; flex-wrap: nowrap; }
h2 { margin: 0; }
</style>
