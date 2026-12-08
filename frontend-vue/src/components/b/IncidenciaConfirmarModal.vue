<script setup lang="ts">
// M-43 (REQ-B-07) · Confirmar / validar reporte preliminar (exclusivo rol_funcionario) · Autoría: Aaron Rojas
// Permite ajustar opcionalmente severidad, fecha estimada de resolución o narrativa antes de insertar en GESTIONA.
import { computed, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { aFecha, fechaHora } from '@/lib/formato'
import {
  aInputDateTimeLocal, aIsoLocalDateTime, codigoIncidencia,
  type CatalogosB, type IncidenciaResumen,
} from '@/lib/moduloB'
import Modal from '@/components/Modal.vue'
import Icono from '@/components/Icono.vue'

const props = defineProps<{
  incidencia: IncidenciaResumen
  catalogos: CatalogosB | null
}>()

const emit = defineEmits<{
  cerrar: []
  confirmada: []
}>()

const guardando = ref(false)
const errorForm = ref('')

const severidades = computed(() => props.catalogos?.severidadesIncidencia ?? ['bajo', 'medio', 'crítico'])

const form = reactive({
  severidad: props.incidencia.severidad || 'medio',
  fechaEstimadaResolucion: aInputDateTimeLocal(props.incidencia.fechaestimadaresolucion),
  narrativa: props.incidencia.narrativa || '',
})

const fechaValida = computed(() => {
  const det = aFecha(props.incidencia.fechahoradeteccion)
  const est = aFecha(form.fechaEstimadaResolucion)
  if (!est) return false
  if (!det) return true
  return est.getTime() >= det.getTime()
})

const valido = computed(() => fechaValida.value && form.narrativa.trim().length >= 5 && !!form.severidad)

async function confirmar() {
  if (!valido.value) return
  guardando.value = true
  errorForm.value = ''
  try {
    const payload = {
      severidad: form.severidad,
      fechaEstimadaResolucion: aIsoLocalDateTime(form.fechaEstimadaResolucion),
      narrativa: form.narrativa.trim(),
    }
    const { data } = await http.post(`/b/incidencias/${props.incidencia.numeroreporte}/confirmar`, payload)
    avisar(data?.mensaje ?? `Incidencia #${props.incidencia.numeroreporte} confirmada y activada.`)
    emit('confirmada')
  } catch (e) {
    errorForm.value = mensajeError(e)
  } finally {
    guardando.value = false
  }
}
</script>

<template>
  <Modal
    :ancho="640"
    :titulo="`Validar incidencia ${codigoIncidencia(incidencia.numeroreporte, incidencia.fechahoradeteccion)}`"
    :subtitulo="`${incidencia.tipoobjeto === 'hito' ? 'Hito' : 'Tramo'}: ${incidencia.objetoafectado}`"
    @cerrar="emit('cerrar')"
  >
    <div class="pila">
      <p v-if="errorForm" class="aviso error" role="alert">
        <Icono nombre="incidencia" :tam="16" /><span>{{ errorForm }}</span>
      </p>

      <p class="aviso info">
        <Icono nombre="escudo" :tam="16" />
        <span>
          Al confirmar este reporte preliminar (<b>REQ-B-07</b>), se registrará tu cédula en <code>GESTIONA</code>, la incidencia pasará a estatus <b>«activo»</b> y se emitirán las notificaciones <code>VA-B-01</code> al reportante, a los funcionarios y a las instituciones.
          Antes de activar puedes ajustar severidad, fecha estimada o narrativa si corresponde.
        </span>
      </p>

      <div class="meta-resumen peq">
        <span><b>Detección original:</b> {{ fechaHora(incidencia.fechahoradeteccion) }}</span>
        <span><b>Reportado por:</b> {{ incidencia.nombrereportante ?? `#${incidencia.idusuarioreporta}` }}</span>
      </div>

      <div class="fila-campos">
        <div class="campo">
          <label>Severidad validada <span class="req">*</span></label>
          <select v-model="form.severidad" required>
            <option v-for="s in severidades" :key="s" :value="s">{{ s }}</option>
          </select>
        </div>

        <div class="campo">
          <label>Fecha estimada de resolución <span class="req">*</span></label>
          <input v-model="form.fechaEstimadaResolucion" type="datetime-local" required />
          <span v-if="!fechaValida" class="ayuda err-txt">Debe ser igual o posterior a la fecha de detección.</span>
        </div>
      </div>

      <p v-if="incidencia.tipoobjeto === 'tramo' && form.severidad === 'crítico'" class="aviso alerta">
        <Icono nombre="incidencia" :tam="16" />
        <span>
          <b>Atención:</b> al activar una incidencia <b>crítica</b> sobre un tramo vial, el tramo pasará automáticamente a <b>«cierre total»</b>.
        </span>
      </p>

      <div class="campo">
        <label>Narrativa confirmada <span class="req">*</span></label>
        <textarea v-model="form.narrativa" rows="3" maxlength="1000" required />
      </div>
    </div>

    <template #pie>
      <button type="button" class="boton secundario" :disabled="guardando" @click="emit('cerrar')">Cancelar</button>
      <button type="button" class="boton verde" :disabled="guardando || !valido" @click="confirmar">
        <Icono nombre="check" :tam="15" />{{ guardando ? 'Validando…' : 'Confirmar y activar' }}
      </button>
    </template>
  </Modal>
</template>

<style scoped>
.meta-resumen { display: flex; flex-wrap: wrap; gap: 12px 20px; padding: 10px 12px; background: #f8f9fc; border: 1px solid var(--borde); border-radius: 8px; color: var(--texto-2); }
.err-txt { color: var(--rojo) !important; font-weight: 600; }
</style>
