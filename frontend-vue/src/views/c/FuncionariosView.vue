<script setup lang="ts">
// M-20 · Funcionarios de la institución y designación del enlace · Autoría: Nadibeth Buiz
// REQ-C-05 (U: designar enlace) y REQ-C-09 (CRUD de funcionarios). Cada funcionario pertenece a una
// sola institución (PERTENECE_A). Exactamente uno es el enlace (TIENE_ENLACE, RE-31): al designar a
// otro, el anterior deja de serlo. No se elimina al enlace ni a quien gestionó incidencias (FK RESTRICT).
import { computed, onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { ui, avisar } from '@/stores/ui'
import { capital } from '@/lib/formato'
import Icono from '@/components/Icono.vue'
import Avatar from '@/components/Avatar.vue'
import Modal from '@/components/Modal.vue'

type Fila = Record<string, any>
const rif = computed(() => sesion.usuario!.identificador)
const ficha = ref<Fila | null>(null)
const funcionarios = ref<Fila[]>([])
const panelEnlace = ref(true)
const candidato = ref('')

async function cargar() {
  try {
    const [f, l] = await Promise.all([http.get(`/c/instituciones/${rif.value}/ficha`), http.get(`/c/instituciones/${rif.value}/funcionarios-detalle`)])
    ficha.value = f.data
    funcionarios.value = l.data
    candidato.value = funcionarios.value.find((x) => x.esenlace)?.cedulafuncionario ?? ''
  } catch (e) { avisar(mensajeError(e), 'error') }
}
onMounted(cargar)

const enlace = computed(() => funcionarios.value.find((x) => x.esenlace))
const visibles = computed(() => {
  const q = ui.busqueda.trim().toLowerCase()
  return q ? funcionarios.value.filter((f) => `${f.cedulafuncionario} ${f.nombres} ${f.apellidos} ${f.cargo}`.toLowerCase().includes(q)) : funcionarios.value
})
const cedulaBonita = (c: string) => c.replace(/^([VE])-(\d+)$/, (_, l, n) => `${l}-${Number(n).toLocaleString('es-VE')}`)

async function designar() {
  if (!candidato.value || candidato.value === enlace.value?.cedulafuncionario) return
  try {
    const { data } = await http.put(`/c/instituciones/${rif.value}/enlace`, { cedula: candidato.value })
    avisar(data.mensaje)
    await cargar()
  } catch (e) { avisar(mensajeError(e), 'error', 6500) }
}

// ---------------- Alta / edición
const modal = ref<'nuevo' | 'editar' | null>(null)
const form = reactive({ cedula: '', nombres: '', apellidos: '', cargo: '', correo: '', clave: '' })
const guardando = ref(false)
function nuevo() { Object.assign(form, { cedula: 'V-', nombres: '', apellidos: '', cargo: '', correo: '', clave: '' }); modal.value = 'nuevo' }
function editar(f: Fila) { Object.assign(form, { cedula: f.cedulafuncionario, nombres: f.nombres, apellidos: f.apellidos, cargo: f.cargo, correo: f.correoinstitucional, clave: '' }); modal.value = 'editar' }
async function guardar() {
  guardando.value = true
  try {
    const r = modal.value === 'nuevo'
      ? await http.post(`/c/instituciones/${rif.value}/funcionarios`, form)
      : await http.put(`/c/funcionarios/${encodeURIComponent(form.cedula)}`, form)
    avisar(r.data.mensaje)
    modal.value = null
    await cargar()
  } catch (e) { avisar(mensajeError(e), 'error', 6500) } finally { guardando.value = false }
}
async function eliminar(f: Fila) {
  if (!confirm(`¿Eliminar a ${f.nombres} ${f.apellidos} (${f.cedulafuncionario}) y su cuenta?`)) return
  try {
    const { data } = await http.delete(`/c/funcionarios/${encodeURIComponent(f.cedulafuncionario)}`)
    avisar(data.mensaje)
    await cargar()
  } catch (e) { avisar(mensajeError(e), 'error', 7000) }
}
const borrable = (f: Fila) => !f.esenlace && Number(f.activas) + Number(f.cerradas) === 0
</script>

<template>
  <Teleport defer to="#acciones-barra">
    <button class="boton" @click="nuevo"><Icono nombre="mas" :tam="15" />Registrar funcionario</button>
  </Teleport>

  <section v-if="ficha" class="tarjeta inst">
    <span class="inst-ico"><Icono nombre="institucion" :tam="22" /></span>
    <div class="inst-txt">
      <h2>{{ ficha.denominacionoficial }}</h2>
      <div class="fila envolver">
        <span class="chip azul">Nivel territorial: {{ ficha.nivelterritorial }}</span>
        <span class="chip borde mono">RIF {{ ficha.rifinstitucion }}</span>
        <span class="chip borde">{{ ficha.decretoadscripcion }}</span>
        <span class="chip borde">{{ ficha.funcionarios }} funcionarios</span>
      </div>
    </div>
    <div v-if="enlace" class="enlace-actual">
      <Avatar :nombre="`${enlace.nombres} ${enlace.apellidos}`" :tam="34" color="#e07a2e" />
      <div><small>Enlace actual</small><strong>{{ enlace.nombres }} {{ enlace.apellidos }}</strong></div>
    </div>
  </section>

  <div :class="panelEnlace ? 'col-lateral' : ''">
    <section class="tarjeta">
      <div class="tarjeta-cab">
        <div>
          <h2>Funcionarios de la institución</h2>
          <small>Cada uno pertenece a una sola institución (PERTENECE_A). Solo se elimina si no es el enlace y no ha reportado ni gestionado incidencias; por eso se usa la papelera activa.</small>
        </div>
        <button v-if="!panelEnlace" class="boton secundario" @click="panelEnlace = true"><Icono nombre="enlace" :tam="14" />Designar enlace</button>
      </div>
      <div class="tabla-marco">
        <table class="tabla">
          <thead><tr><th>Cédula</th><th>Funcionario, cargo y correo</th><th>Incidencias</th><th></th></tr></thead>
          <tbody>
            <tr v-for="f in visibles" :key="f.cedulafuncionario">
              <td class="fuerte">{{ cedulaBonita(f.cedulafuncionario) }}</td>
              <td>
                <div class="fila">
                  <Avatar :nombre="`${f.nombres} ${f.apellidos}`" :tam="32" />
                  <div>
                    <div class="fila"><strong>{{ f.nombres }} {{ f.apellidos }}</strong><span v-if="f.esenlace" class="chip oro punto mini-chip">Enlace</span></div>
                    <div class="mini tenue">{{ capital(f.cargo) }}</div>
                    <div class="mini tenue">{{ f.correoinstitucional }}</div>
                  </div>
                </div>
              </td>
              <td>
                <span class="chip" :class="Number(f.activas) > 0 ? 'naranja' : ''">{{ f.activas }} activas</span>
                <div class="mini tenue">{{ f.cerradas }} cerradas</div>
              </td>
              <td class="acciones-fila">
                <button class="boton texto icono" title="Editar" @click="editar(f)"><Icono nombre="editar" :tam="15" /></button>
                <button class="boton texto icono" :class="{ rojo: borrable(f) }" :title="borrable(f) ? 'Eliminar' : f.esenlace ? 'Es el enlace (RE-31)' : 'Tiene incidencias gestionadas'" @click="eliminar(f)">
                  <Icono nombre="borrar" :tam="15" />
                </button>
              </td>
            </tr>
            <tr v-if="!visibles.length"><td colspan="4" class="vacio">Sin funcionarios.</td></tr>
          </tbody>
        </table>
      </div>
    </section>

    <section v-if="panelEnlace" class="tarjeta enlace-panel">
      <div class="tarjeta-cab">
        <div><h2>Designar enlace</h2><small>Elige a otro funcionario de esta institución.</small></div>
        <button class="boton texto icono" aria-label="Cerrar" @click="panelEnlace = false"><Icono nombre="x" :tam="15" /></button>
      </div>
      <div class="pila">
        <label v-for="f in funcionarios" :key="f.cedulafuncionario" class="opcion-enlace" :class="{ elegido: candidato === f.cedulafuncionario }">
          <input v-model="candidato" type="radio" name="enlace" :value="f.cedulafuncionario" />
          <Avatar :nombre="`${f.nombres} ${f.apellidos}`" :tam="28" />
          <div><strong>{{ f.nombres }} {{ f.apellidos }}</strong><small>{{ capital(f.cargo) }}</small></div>
          <span v-if="f.esenlace" class="chip oro mini-chip derecha">Actual</span>
        </label>
      </div>
      <p class="aviso info peq"><Icono nombre="info" :tam="15" /><span><b>Exactamente un enlace</b> por institución, y debe ser uno de sus funcionarios (TIENE_ENLACE, RE-31). Al designar a otro, el anterior deja de serlo.</span></p>
      <div class="fila pie-enlace">
        <button class="boton secundario" @click="candidato = enlace?.cedulafuncionario ?? ''">Cancelar</button>
        <button class="boton" :disabled="!candidato || candidato === enlace?.cedulafuncionario" @click="designar"><Icono nombre="enlace" :tam="14" />Designar</button>
      </div>
    </section>
  </div>

  <Modal v-if="modal" :titulo="modal === 'nuevo' ? 'Registrar funcionario' : `Editar ${form.cedula}`" subtitulo="REQ-C-09 · el funcionario lo registra su institución" @cerrar="modal = null">
    <form id="form-func" class="pila" @submit.prevent="guardar">
      <div class="fila-campos">
        <div class="campo"><label>Cédula <span class="req">*</span></label><input v-model="form.cedula" required pattern="[VEve]-[0-9]{6,9}" :disabled="modal === 'editar'" placeholder="V-12345678" /><span class="ayuda">V- o E- y 6 a 9 dígitos</span></div>
        <div class="campo"><label>Cargo <span class="req">*</span></label><input v-model="form.cargo" required maxlength="80" /></div>
      </div>
      <div class="fila-campos">
        <div class="campo"><label>Nombres <span class="req">*</span></label><input v-model="form.nombres" required maxlength="60" /></div>
        <div class="campo"><label>Apellidos <span class="req">*</span></label><input v-model="form.apellidos" required maxlength="60" /></div>
      </div>
      <div class="campo"><label>Correo institucional <span class="req">*</span></label><input v-model="form.correo" type="email" required /></div>
      <div v-if="modal === 'nuevo'" class="campo"><label>Contraseña inicial <span class="req">*</span></label><input v-model="form.clave" type="password" minlength="8" required /><span class="ayuda">Mínimo 8 caracteres; se guarda cifrada con bcrypt.</span></div>
    </form>
    <template #pie>
      <button class="boton secundario" @click="modal = null">Cancelar</button>
      <button class="boton" form="form-func" :disabled="guardando"><Icono nombre="check" :tam="15" />{{ guardando ? 'Guardando…' : 'Guardar' }}</button>
    </template>
  </Modal>
</template>

<style scoped>
.inst { display: flex; align-items: center; gap: 14px; margin-bottom: 16px; flex-wrap: wrap; }
.inst-ico { width: 46px; height: 46px; border-radius: 12px; background: var(--primario-suave); color: var(--primario); display: grid; place-items: center; }
.inst-txt { flex: 1; min-width: 260px; display: flex; flex-direction: column; gap: 6px; }
.inst-txt h2 { font-size: 17px; }
.enlace-actual { display: flex; align-items: center; gap: 10px; padding: 8px 12px; border-radius: 10px; background: var(--naranja-suave); border: 1px solid #f8d3ae; }
.enlace-actual small { display: block; font-size: 10px; font-weight: 700; letter-spacing: .08em; text-transform: uppercase; color: var(--naranja); }
.enlace-actual strong { font-size: 13px; }
.mini-chip { font-size: 10.5px; padding: 1px 7px; }
.acciones-fila { white-space: nowrap; text-align: right; }
.acciones-fila .rojo { color: var(--rojo); }
.opcion-enlace { display: flex; align-items: center; gap: 10px; padding: 9px 10px; border: 1px solid var(--borde); border-radius: 10px; cursor: pointer; }
.opcion-enlace.elegido { border-color: var(--primario); background: #f5f8ff; }
.opcion-enlace input { accent-color: var(--primario); }
.opcion-enlace div { display: flex; flex-direction: column; }
.opcion-enlace small { color: var(--tenue); font-size: 11px; }
.enlace-panel .aviso { margin-top: 12px; }
.pie-enlace { justify-content: flex-end; margin-top: 12px; }
</style>
