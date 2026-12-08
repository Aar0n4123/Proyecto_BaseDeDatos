<script setup lang="ts">
// Módulo A · Agenda cultural (visitante) y gestión de eventos (REQ-A-06: institución y
// administrador) con su hito sede (se_celebra_en) · Autoría: Stephany Trias
import { computed, onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { avisar } from '@/stores/ui'
import { fechaHora, numero } from '@/lib/formato'
import type { Columna } from '@/config/reportes'
import TablaDatos from '@/components/TablaDatos.vue'
import Modal from '@/components/Modal.vue'
import Icono from '@/components/Icono.vue'
import Kpi from '@/components/Kpi.vue'

type Fila = Record<string, any>
const gestiona = computed(() => ['institucion', 'admin'].includes(String(sesion.usuario?.tipoActor)))
const eventos = ref<Fila[]>([])
const hitos = ref<Fila[]>([])
const situacion = ref(gestiona.value ? '' : 'próximo')

const columnas: Columna[] = [
  { clave: 'codigo', titulo: 'Código' }, { clave: 'nombre', titulo: 'Evento' },
  { clave: 'inicio', titulo: 'Inicio', tipo: 'fechahora' }, { clave: 'fin', titulo: 'Fin', tipo: 'fechahora' },
  { clave: 'sedes', titulo: 'Hito sede' }, { clave: 'situacion', titulo: 'Situación' },
]

async function cargar() {
  try {
    const [e, c] = await Promise.all([http.get('/a/eventos'), http.get('/a/catalogos')])
    eventos.value = e.data
    hitos.value = c.data.hitos
  } catch (e) { avisar(mensajeError(e), 'error') }
}
onMounted(cargar)

const filas = computed(() => eventos.value.filter((e) => !situacion.value || e.situacion === situacion.value))
const cuenta = (s: string) => eventos.value.filter((e) => e.situacion === s).length

// ---------------- CRUD
const modal = ref<'nuevo' | 'editar' | null>(null)
const guardando = ref(false)
const detalle = ref<Fila | null>(null)
const vacio = () => ({ codigo: '', nombre: '', descripcion: '', inicio: '', fin: '', sede: '' })
const form = reactive(vacio())
const claveHito = (h: Fila) => [h.estado, h.municipio, h.parroquia, h.hito].join('|')

function nuevo() { Object.assign(form, vacio()); modal.value = 'nuevo' }
function editar(e: Fila) {
  Object.assign(form, { codigo: e.codigo, nombre: e.nombre, descripcion: e.descripcion,
    inicio: String(e.inicio).slice(0, 16), fin: String(e.fin).slice(0, 16),
    sede: [e.estadohito, e.municipiohito, e.parroquiahito, e.nombrehito].join('|') })
  modal.value = 'editar'
}
async function guardar() {
  guardando.value = true
  const [estadoHito, municipioHito, parroquiaHito, nombreHito] = form.sede.split('|')
  const cuerpo = { codigo: form.codigo, nombre: form.nombre, descripcion: form.descripcion, inicio: form.inicio, fin: form.fin,
    estadoHito, municipioHito, parroquiaHito, nombreHito }
  try {
    const r = modal.value === 'nuevo' ? await http.post('/a/eventos', cuerpo) : await http.put(`/a/eventos/${encodeURIComponent(form.codigo)}`, cuerpo)
    avisar(r.data.mensaje); modal.value = null; await cargar()
  } catch (e) { avisar(mensajeError(e), 'error') } finally { guardando.value = false }
}
async function eliminar(e: Fila) {
  if (!window.confirm(`¿Eliminar el evento «${e.nombre}»?`)) return
  try { avisar((await http.delete(`/a/eventos/${encodeURIComponent(e.codigo)}`)).data.mensaje); await cargar() }
  catch (err) { avisar(mensajeError(err), 'error') }
}
</script>

<template>
  <div class="pila">
    <div class="kpis">
      <Kpi icono="eventos" tono="azul" :valor="numero(eventos.length)" etiqueta="Eventos registrados" />
      <Kpi icono="calendario" tono="verde" :valor="numero(cuenta('próximo'))" etiqueta="Próximos" />
      <Kpi icono="reloj" tono="naranja" :valor="numero(cuenta('en curso'))" etiqueta="En curso" />
      <Kpi icono="historial" tono="oro" :valor="numero(cuenta('finalizado'))" etiqueta="Finalizados" />
    </div>
    <section class="tarjeta">
      <div class="fila entre">
        <div><h2>{{ gestiona ? 'Eventos culturales' : 'Agenda cultural' }}</h2>
          <small class="sub">REQ-A-06 · actividades culturales y eventos temporales en los hitos.</small></div>
        <button v-if="gestiona" class="boton" @click="nuevo"><Icono nombre="mas" :tam="15" />Nuevo evento</button>
      </div>
      <div class="fila filtros">
        <div class="campo"><label>Situación</label>
          <select v-model="situacion"><option value="">Todos</option><option value="próximo">Próximos</option><option value="en curso">En curso</option><option value="finalizado">Finalizados</option></select></div>
      </div>
      <TablaDatos :filas="filas" :columnas="columnas">
        <template #acciones="{ fila }">
          <div class="fila acciones">
            <button class="boton secundario mini" @click="detalle = fila"><Icono nombre="ojo" :tam="13" />Ver</button>
            <template v-if="gestiona">
              <button class="boton secundario mini" title="Editar" @click="editar(fila)"><Icono nombre="editar" :tam="13" /></button>
              <button class="boton peligro mini" title="Eliminar" @click="eliminar(fila)"><Icono nombre="borrar" :tam="13" /></button>
            </template>
          </div>
        </template>
      </TablaDatos>
    </section>
  </div>

  <Modal v-if="detalle" :titulo="detalle.nombre" :subtitulo="`${detalle.codigo} · ${fechaHora(detalle.inicio)} → ${fechaHora(detalle.fin)}`" @cerrar="detalle = null">
    <p>{{ detalle.descripcion }}</p>
    <p class="tenue"><Icono nombre="hito" :tam="14" /> {{ detalle.sedes || 'Sin hito sede' }}</p>
  </Modal>

  <Modal v-if="modal" :titulo="modal === 'nuevo' ? 'Nuevo evento' : `Editar ${form.codigo}`" subtitulo="REQ-A-06 · institución o administrador" :ancho="640" @cerrar="modal = null">
    <form id="form-evento" class="pila" @submit.prevent="guardar">
      <div class="fila-campos">
        <div class="campo"><label>Código <span class="req">*</span></label><input v-model="form.codigo" required maxlength="15" placeholder="EV-2026-030" :disabled="modal === 'editar'" /></div>
        <div class="campo"><label>Nombre <span class="req">*</span></label><input v-model="form.nombre" required maxlength="120" /></div>
      </div>
      <div class="campo"><label>Descripción <span class="req">*</span></label><textarea v-model="form.descripcion" required rows="3" /></div>
      <div class="fila-campos">
        <div class="campo"><label>Inicio <span class="req">*</span></label><input v-model="form.inicio" type="datetime-local" required /></div>
        <div class="campo"><label>Fin <span class="req">*</span></label><input v-model="form.fin" type="datetime-local" required /><span class="ayuda">Debe ser posterior al inicio.</span></div>
      </div>
      <div class="campo"><label>Hito sede <span class="req">*</span></label>
        <select v-model="form.sede" required :disabled="modal === 'editar'"><option v-for="h in hitos" :key="claveHito(h)" :value="claveHito(h)">{{ h.hito }} · {{ h.municipio }}, {{ h.estado }}</option></select></div>
    </form>
    <template #pie>
      <button class="boton secundario" @click="modal = null">Cancelar</button>
      <button class="boton" form="form-evento" :disabled="guardando"><Icono nombre="check" :tam="15" />{{ guardando ? 'Guardando…' : 'Guardar' }}</button>
    </template>
  </Modal>
</template>

<style scoped>
.kpis { display: grid; grid-template-columns: repeat(auto-fit, minmax(190px, 1fr)); gap: 12px; }
.filtros { gap: 12px; margin: 12px 0; }
.acciones { gap: 6px; justify-content: flex-end; }
</style>
