<script setup lang="ts">
// Módulo A · M-25 · Catálogo de categorías y clasificación de hitos (REQ-A-05)
// CRUD del administrador. Renombrar propaga el nombre a clasifica_hito y clasifica_ruta
// (ON UPDATE CASCADE); no se borra una categoría en uso (ON DELETE RESTRICT). Los hitos se
// clasifican desde M-24 (formulario del hito) · Autoría: Stephany Trias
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
const categorias = ref<Fila[]>([])
const cargando = ref(true)
const columnas: Columna[] = [
  { clave: 'categoria', titulo: 'Categoría' }, { clave: 'descripcion', titulo: 'Descripción' },
  { clave: 'hitos', titulo: 'Hitos clasificados', tipo: 'numero' }, { clave: 'rutas', titulo: 'Rutas clasificadas', tipo: 'numero' },
]

async function cargar() {
  cargando.value = true
  try { categorias.value = (await http.get('/a/categorias')).data }
  catch (e) { avisar(mensajeError(e), 'error') } finally { cargando.value = false }
}
onMounted(cargar)

const enUso = computed(() => categorias.value.filter((c) => Number(c.hitos) + Number(c.rutas) > 0).length)
const masUsada = computed(() => [...categorias.value].sort((a, b) => Number(b.hitos) - Number(a.hitos))[0])

const modal = ref<'nueva' | 'editar' | null>(null)
const form = reactive({ original: '', categoria: '', descripcion: '' })
const guardando = ref(false)
function nueva() { Object.assign(form, { original: '', categoria: '', descripcion: '' }); modal.value = 'nueva' }
function editar(c: Fila) { Object.assign(form, { original: c.categoria, categoria: c.categoria, descripcion: c.descripcion }); modal.value = 'editar' }
async function guardar() {
  guardando.value = true
  try {
    const r = modal.value === 'nueva' ? await http.post('/a/categorias', form) : await http.put('/a/categorias', form)
    avisar(r.data.mensaje); modal.value = null; await cargar()
  } catch (e) { avisar(mensajeError(e), 'error') } finally { guardando.value = false }
}
async function eliminar(c: Fila) {
  const uso = Number(c.hitos) + Number(c.rutas)
  if (uso > 0) { avisar(`No se puede eliminar «${c.categoria}»: clasifica ${c.hitos} hito(s) y ${c.rutas} ruta(s) (ON DELETE RESTRICT). Quítala primero de esos hitos y rutas.`, 'error'); return }
  if (!window.confirm(`¿Eliminar la categoría «${c.categoria}»?`)) return
  try { avisar((await http.delete('/a/categorias', { params: { categoria: c.categoria } })).data.mensaje); await cargar() }
  catch (e) { avisar(mensajeError(e), 'error') }
}
</script>

<template>
  <div class="pila">
    <div class="kpis">
      <Kpi icono="tag" tono="azul" :valor="numero(categorias.length)" etiqueta="Categorías" />
      <Kpi icono="check" tono="verde" :valor="numero(enUso)" etiqueta="En uso" />
      <Kpi icono="hito" tono="naranja" :valor="masUsada ? masUsada.categoria : '—'" :etiqueta="masUsada ? `Más usada · ${masUsada.hitos} hitos` : 'Más usada'" />
    </div>

    <section class="tarjeta">
      <div class="fila entre">
        <div><h2>Catálogo de categorías</h2>
          <small class="sub">REQ-A-05 · los hitos se clasifican desde su formulario (M-24); todo hito tiene al menos una categoría (RR-A-03).</small></div>
        <button class="boton" @click="nueva"><Icono nombre="mas" :tam="15" />Nueva categoría</button>
      </div>
      <p v-if="cargando" class="tenue">Cargando…</p>
      <TablaDatos v-else :filas="categorias" :columnas="columnas" titulo="Categorías">
        <template #acciones="{ fila }">
          <div class="fila acciones">
            <button class="boton secundario mini" title="Editar" @click="editar(fila)"><Icono nombre="editar" :tam="13" /></button>
            <button class="boton peligro mini" title="Eliminar" @click="eliminar(fila)"><Icono nombre="borrar" :tam="13" /></button>
          </div>
        </template>
      </TablaDatos>
    </section>
  </div>

  <Modal v-if="modal" :titulo="modal === 'nueva' ? 'Nueva categoría' : `Editar ${form.original}`" subtitulo="REQ-A-05 · solo el administrador" @cerrar="modal = null">
    <form id="form-categoria" class="pila" @submit.prevent="guardar">
      <div class="campo"><label>Nombre <span class="req">*</span></label><input v-model="form.categoria" required maxlength="60" />
        <span v-if="modal === 'editar'" class="ayuda">Si cambias el nombre, se actualiza solo en todos los hitos y rutas que la usan (ON UPDATE CASCADE).</span></div>
      <div class="campo"><label>Descripción <span class="req">*</span></label><textarea v-model="form.descripcion" required rows="3" /></div>
    </form>
    <template #pie>
      <button class="boton secundario" @click="modal = null">Cancelar</button>
      <button class="boton" form="form-categoria" :disabled="guardando"><Icono nombre="check" :tam="15" />{{ guardando ? 'Guardando…' : 'Guardar' }}</button>
    </template>
  </Modal>
</template>

<style scoped>
.kpis { display: grid; grid-template-columns: repeat(auto-fit, minmax(190px, 1fr)); gap: 12px; }
.acciones { gap: 6px; justify-content: flex-end; }
h2 { margin: 0; }
</style>
