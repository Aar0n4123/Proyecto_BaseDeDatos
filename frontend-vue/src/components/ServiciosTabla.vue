<script setup lang="ts">
// Servicios publicados por un oferente con su CRUD (REQ-C-06, M-05) · Autoría: Nadibeth Buiz
// El código es único (PK) y el uso indica si el servicio está en experiencias o tiene reservas.
// Si se intenta borrar uno en uso, la FK RESTRICT de la base lo impide y se muestra el motivo.
import { computed, onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { ui, avisar } from '@/stores/ui'
import { dinero } from '@/lib/formato'
import Icono from './Icono.vue'
import Modal from './Modal.vue'

const props = withDefaults(defineProps<{ compacto?: boolean }>(), { compacto: false })
const emit = defineEmits<{ cambio: [] }>()

type Fila = Record<string, any>
const filas = ref<Fila[]>([])
const cargando = ref(true)
const tipologias = ref<string[]>([])

const ICONO_TIPO: Record<string, string> = { hospedaje: 'cama', alimentación: 'plato', transporte: 'bus', guiado: 'guias', cultural: 'paleta',
  artesanía: 'paleta', permiso: 'documento', recreación: 'caballo' }

async function cargar() {
  if (!sesion.usuario) return
  cargando.value = true
  try {
    filas.value = (await http.get(`/c/oferentes/${sesion.usuario.idUsuario}/servicios`)).data
  } catch (e) {
    avisar(mensajeError(e), 'error')
  } finally {
    cargando.value = false
  }
}
onMounted(async () => {
  cargar()
  try { tipologias.value = (await http.get('/publico/catalogos')).data.tipologias } catch { tipologias.value = [] }
})

const visibles = computed(() => {
  const q = ui.busqueda.trim().toLowerCase()
  return q ? filas.value.filter((f) => `${f.codigoservicio} ${f.nombreservicio} ${f.tipologia}`.toLowerCase().includes(q)) : filas.value
})

function uso(f: Fila) {
  if (Number(f.enexperiencias) > 0) return { texto: `En ${f.enexperiencias} experiencia${Number(f.enexperiencias) > 1 ? 's' : ''}`, tono: 'azul' }
  if (Number(f.reservaspendientes) > 0) return { texto: 'Reservado', tono: 'naranja' }
  if (Number(f.reservas) > 0) return { texto: `${f.reservas} reservas`, tono: 'verde' }
  return { texto: 'Sin uso', tono: '' }
}
const enUso = (f: Fila) => Number(f.enexperiencias) > 0 || Number(f.reservas) > 0

// ---------------- Formulario (crear / editar)
const editando = ref<string | null>(null)
const abierto = ref(false)
const guardando = ref(false)
const vacio = () => ({ codigoServicio: '', nombreServicio: '', tipologia: '', descripcion: '', precio: 0, latitud: 8.5897, longitud: -71.1561, elevacion: 1600 })
const form = reactive(vacio())

function nuevo() {
  Object.assign(form, vacio())
  const n = filas.value.length + 1
  form.codigoServicio = `SRV-${String(100 + n).padStart(4, '0')}`
  editando.value = null
  abierto.value = true
}
function editar(f: Fila) {
  Object.assign(form, { codigoServicio: f.codigoservicio, nombreServicio: f.nombreservicio, tipologia: f.tipologia, descripcion: f.descripcion,
    precio: Number(f.precio), latitud: Number(f.latitud), longitud: Number(f.longitud), elevacion: Number(f.elevacion) })
  editando.value = f.codigoservicio
  abierto.value = true
}
async function guardar() {
  guardando.value = true
  try {
    const cuerpo = { ...form, idUsuarioOferente: sesion.usuario!.idUsuario }
    const r = editando.value ? await http.put(`/c/servicios/${encodeURIComponent(editando.value)}`, cuerpo) : await http.post('/c/servicios', cuerpo)
    avisar(r.data.mensaje)
    abierto.value = false
    await cargar()
    emit('cambio')
  } catch (e) {
    avisar(mensajeError(e), 'error', 6500)
  } finally {
    guardando.value = false
  }
}
async function borrar(f: Fila) {
  if (!confirm(`¿Eliminar el servicio ${f.codigoservicio} · ${f.nombreservicio}?`)) return
  try {
    const r = await http.delete(`/c/servicios/${encodeURIComponent(f.codigoservicio)}`)
    avisar(r.data.mensaje)
    await cargar()
    emit('cambio')
  } catch (e) {
    avisar(mensajeError(e), 'error', 6500)
  }
}
defineExpose({ nuevo, cargar })
</script>

<template>
  <section class="tarjeta">
    <div class="tarjeta-cab">
      <div>
        <h2>Servicios publicados</h2>
        <small>Nombre único por oferente (RE-32). Solo se retira si no está incluido en experiencias ni reservado (REQ-C-06).</small>
      </div>
      <button class="boton" @click="nuevo"><Icono nombre="mas" :tam="15" />Publicar servicio</button>
    </div>
    <p v-if="cargando" class="cargando">Cargando servicios…</p>
    <div v-else class="tabla-marco">
      <table class="tabla">
        <thead>
          <tr><th>Código</th><th>Servicio y ubicación</th><th>Tipología</th><th class="num">Precio</th><th>Uso</th><th></th></tr>
        </thead>
        <tbody>
          <tr v-for="f in (props.compacto ? visibles.slice(0, 6) : visibles)" :key="f.codigoservicio">
            <td class="mono fuerte">{{ f.codigoservicio }}</td>
            <td>
              <strong>{{ f.nombreservicio }}</strong>
              <div class="mini tenue">{{ Number(f.latitud).toFixed(4) }}, {{ Number(f.longitud).toFixed(4) }} · {{ Number(f.elevacion).toLocaleString('es-VE') }} m</div>
            </td>
            <td><span class="tipologia"><Icono :nombre="ICONO_TIPO[f.tipologia] ?? 'servicios'" :tam="14" />{{ f.tipologia }}</span></td>
            <td class="num fuerte">{{ dinero(f.precio) }}</td>
            <td><span class="chip punto" :class="uso(f).tono">{{ uso(f).texto }}</span></td>
            <td class="acciones-fila">
              <button class="boton texto icono" title="Editar" @click="editar(f)"><Icono nombre="editar" :tam="15" /></button>
              <button class="boton texto icono" :class="{ rojo: !enUso(f) }" :title="enUso(f) ? 'En uso: no se puede eliminar' : 'Eliminar'" @click="borrar(f)">
                <Icono nombre="borrar" :tam="15" />
              </button>
            </td>
          </tr>
          <tr v-if="!visibles.length"><td colspan="6" class="vacio">Aún no publicas servicios.</td></tr>
        </tbody>
      </table>
    </div>
    <p v-if="props.compacto && visibles.length > 6" class="mini tenue mas-filas">
      Mostrando 6 de {{ visibles.length }} · <RouterLink to="/c/servicios">ver todos</RouterLink>
    </p>

    <Modal v-if="abierto" :titulo="editando ? `Editar ${editando}` : 'Publicar servicio'" subtitulo="REQ-C-06 · El oferente solo puede ser comercio, guía o institución (RR-C-13)" @cerrar="abierto = false">
      <form id="form-servicio" class="pila" @submit.prevent="guardar">
        <div class="fila-campos">
          <div class="campo"><label>Código <span class="req">*</span></label><input v-model="form.codigoServicio" required maxlength="15" :disabled="!!editando" class="mono" /></div>
          <div class="campo"><label>Tipología <span class="req">*</span></label>
            <input v-model="form.tipologia" list="tipologias" required placeholder="hospedaje, alimentación…" />
            <datalist id="tipologias"><option v-for="t in tipologias" :key="t" :value="t" /></datalist>
          </div>
        </div>
        <div class="campo"><label>Nombre del servicio <span class="req">*</span></label><input v-model="form.nombreServicio" required maxlength="100" /></div>
        <div class="campo"><label>Descripción <span class="req">*</span></label><textarea v-model="form.descripcion" required /></div>
        <div class="fila-campos">
          <div class="campo"><label>Precio (USD) <span class="req">*</span></label><input v-model.number="form.precio" type="number" min="0" step="0.01" required /><span class="ayuda">≥ 0 (RD-09)</span></div>
          <div class="campo"><label>Latitud</label><input v-model.number="form.latitud" type="number" step="0.000001" min="-90" max="90" required /></div>
          <div class="campo"><label>Longitud</label><input v-model.number="form.longitud" type="number" step="0.000001" min="-180" max="180" required /></div>
          <div class="campo"><label>Elevación (m)</label><input v-model.number="form.elevacion" type="number" min="0" step="0.1" required /></div>
        </div>
      </form>
      <template #pie>
        <button class="boton secundario" @click="abierto = false">Cancelar</button>
        <button class="boton" form="form-servicio" :disabled="guardando"><Icono nombre="check" :tam="15" />{{ guardando ? 'Guardando…' : editando ? 'Guardar cambios' : 'Publicar' }}</button>
      </template>
    </Modal>
  </section>
</template>

<style scoped>
.tipologia { display: inline-flex; align-items: center; gap: 6px; color: var(--texto-2); text-transform: capitalize; }
.acciones-fila { white-space: nowrap; text-align: right; }
.acciones-fila .rojo { color: var(--rojo); }
.mas-filas { margin-top: 10px; }
</style>
