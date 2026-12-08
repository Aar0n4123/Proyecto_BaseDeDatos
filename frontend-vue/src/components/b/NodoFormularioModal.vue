<script setup lang="ts">
// M-38 (REQ-B-01) · Crear / Editar Nodo Vial (B-11) · Autoría: Aaron Rojas
import { computed, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import type { NodoVial } from '@/lib/moduloB'
import Modal from '@/components/Modal.vue'
import Icono from '@/components/Icono.vue'

const props = defineProps<{
  nodoEditar?: NodoVial | null
}>()

const emit = defineEmits<{
  cerrar: []
  guardado: [codigoNodo: string]
}>()

const esEdicion = computed(() => !!props.nodoEditar)
const guardando = ref(false)
const errorForm = ref('')

const form = reactive({
  codigoNodo: props.nodoEditar?.codigonodo ?? '',
  latitud: props.nodoEditar ? Number(props.nodoEditar.latitud) : 10.506093,
  longitud: props.nodoEditar ? Number(props.nodoEditar.longitud) : -66.914602,
  elevacion: props.nodoEditar ? Number(props.nodoEditar.elevacion) : 900,
})

const reglas = computed(() => [
  { cod: 'PK', texto: 'Código de nodo no vacío (máx. 20 caracteres)', ok: form.codigoNodo.trim().length > 0 && form.codigoNodo.trim().length <= 20 },
  { cod: 'LAT', texto: 'Latitud entre −90 y 90', ok: Number.isFinite(form.latitud) && form.latitud >= -90 && form.latitud <= 90 },
  { cod: 'LON', texto: 'Longitud entre −180 y 180', ok: Number.isFinite(form.longitud) && form.longitud >= -180 && form.longitud <= 180 },
  { cod: 'ELEV', texto: 'Elevación ≥ 0 msnm (coordenada 3D · D-04)', ok: Number.isFinite(form.elevacion) && form.elevacion >= 0 },
])

const valido = computed(() => reglas.value.every((r) => r.ok))

async function guardar() {
  if (!valido.value) return
  guardando.value = true
  errorForm.value = ''
  const cod = form.codigoNodo.trim().toUpperCase()
  const payload = {
    codigoNodo: cod,
    latitud: Number(form.latitud),
    longitud: Number(form.longitud),
    elevacion: Number(form.elevacion),
  }
  try {
    const resp = esEdicion.value
      ? await http.put(`/b/red-vial/nodos/${encodeURIComponent(cod)}`, payload)
      : await http.post('/b/red-vial/nodos', payload)
    avisar(resp.data?.mensaje ?? `Nodo vial ${cod} guardado.`)
    emit('guardado', cod)
  } catch (e) {
    errorForm.value = mensajeError(e)
  } finally {
    guardando.value = false
  }
}
</script>

<template>
  <Modal
    :ancho="560"
    :titulo="esEdicion ? `Editar nodo vial ${form.codigoNodo}` : 'Nuevo nodo vial (REQ-B-01 · M-38)'"
    subtitulo="Punto tridimensional de conexión entre tramos (Latitud, Longitud, Elevación · D-04)"
    @cerrar="emit('cerrar')"
  >
    <form class="pila" @submit.prevent="guardar">
      <p v-if="errorForm" class="aviso error" role="alert">
        <Icono nombre="incidencia" :tam="16" /><span>{{ errorForm }}</span>
      </p>

      <div class="campo">
        <label>Código de nodo <span class="req">*</span></label>
        <input
          v-model="form.codigoNodo"
          :disabled="esEdicion"
          maxlength="20"
          placeholder="Ej. NOD-CCS-20"
          class="mono"
          required
        />
        <span class="ayuda">Se normaliza automáticamente en mayúsculas (máx. 20 caracteres).</span>
      </div>

      <div class="fila-campos">
        <div class="campo">
          <label>Latitud (°) <span class="req">*</span></label>
          <input v-model.number="form.latitud" type="number" step="0.000001" min="-90" max="90" required />
          <span class="ayuda">Venezuela: ~0.6 a 12.2</span>
        </div>

        <div class="campo">
          <label>Longitud (°) <span class="req">*</span></label>
          <input v-model.number="form.longitud" type="number" step="0.000001" min="-180" max="180" required />
          <span class="ayuda">Venezuela: ~−73.4 a −59.8</span>
        </div>

        <div class="campo">
          <label>Elevación (msnm) <span class="req">*</span></label>
          <input v-model.number="form.elevacion" type="number" step="0.01" min="0" required />
          <span class="ayuda">Base para el Desnivel (RE-27)</span>
        </div>
      </div>

      <section class="reglas-box">
        <span class="etq">Validaciones de dominio (tabla <code>nodo_vial</code>)</span>
        <ul class="reglas">
          <li v-for="r in reglas" :key="r.cod" :class="{ ok: r.ok }">
            <span class="ico-r"><Icono :nombre="r.ok ? 'check' : 'x'" :tam="11" :grosor="3" /></span>
            <b>{{ r.cod }}</b> {{ r.texto }}
          </li>
        </ul>
      </section>
    </form>

    <template #pie>
      <button type="button" class="boton secundario" :disabled="guardando" @click="emit('cerrar')">Cancelar</button>
      <button type="button" class="boton" :disabled="guardando || !valido" @click="guardar">
        <Icono nombre="check" :tam="15" />{{ guardando ? 'Guardando…' : esEdicion ? 'Guardar cambios' : 'Registrar nodo' }}
      </button>
    </template>
  </Modal>
</template>

<style scoped>
.reglas-box { padding: 10px 12px; border: 1px solid var(--borde); border-radius: 10px; background: #fafbfe; }
.reglas { list-style: none; padding: 0; margin: 8px 0 0; display: grid; grid-template-columns: repeat(auto-fit, minmax(220px, 1fr)); gap: 6px 12px; font-size: 12px; color: var(--tenue); }
.reglas li { display: flex; align-items: center; gap: 7px; }
.ico-r { width: 16px; height: 16px; border-radius: 50%; display: grid; place-items: center; color: #fff; background: #dc2626; flex-shrink: 0; }
.reglas li.ok .ico-r { background: #16a34a; }
.reglas li.ok { color: var(--texto-2); }
.reglas b { color: var(--texto); }
</style>
