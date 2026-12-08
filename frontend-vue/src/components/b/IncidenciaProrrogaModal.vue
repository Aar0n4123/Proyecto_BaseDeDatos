<script setup lang="ts">
// M-44 (REQ-B-08 / RE-18 / RR-B-13) · Registrar prórroga inmutable de resolución · Autoría: Aaron Rojas
// Solo disponible para el funcionario que mantiene abierta la gestión de una incidencia en estatus 'activo'.
import { computed, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { aFecha, fechaHora } from '@/lib/formato'
import { aInputDateTimeLocal, aIsoLocalDateTime, codigoIncidencia, type IncidenciaResumen } from '@/lib/moduloB'
import Modal from '@/components/Modal.vue'
import Icono from '@/components/Icono.vue'

const props = defineProps<{
  incidencia: IncidenciaResumen
}>()

const emit = defineEmits<{
  cerrar: []
  registrada: []
}>()

const guardando = ref(false)
const errorForm = ref('')

const baseVigente = computed(() => aFecha(props.incidencia.fecharesolucionvigente) ?? new Date())
const sugerida = new Date(Math.max(baseVigente.value.getTime(), Date.now()) + 7 * 24 * 60 * 60 * 1000)

const form = reactive({
  nuevaFechaResolucion: aInputDateTimeLocal(sugerida),
  justificacion: '',
})

const fechaEstrictamentePosterior = computed(() => {
  const nueva = aFecha(form.nuevaFechaResolucion)
  if (!nueva) return false
  return nueva.getTime() > baseVigente.value.getTime()
})

const reglas = computed(() => [
  {
    cod: 'RE-18 / RR-B-13',
    texto: `Nueva fecha estrictamente posterior a la vigente (${fechaHora(props.incidencia.fecharesolucionvigente)})`,
    ok: fechaEstrictamentePosterior.value,
  },
  {
    cod: 'REQ-B-08',
    texto: 'Justificación oficial documentada (mínimo 8 caracteres)',
    ok: form.justificacion.trim().length >= 8,
  },
])

const valido = computed(() => reglas.value.every((r) => r.ok))

async function guardar() {
  if (!valido.value) return
  guardando.value = true
  errorForm.value = ''
  try {
    const payload = {
      nuevaFechaResolucion: aIsoLocalDateTime(form.nuevaFechaResolucion),
      justificacion: form.justificacion.trim(),
    }
    const { data } = await http.post(`/b/incidencias/${props.incidencia.numeroreporte}/prorrogas`, payload)
    avisar(data?.mensaje ?? `Prórroga registrada en la incidencia #${props.incidencia.numeroreporte}.`)
    emit('registrada')
  } catch (e) {
    errorForm.value = mensajeError(e)
  } finally {
    guardando.value = false
  }
}
</script>

<template>
  <Modal
    :ancho="620"
    :titulo="`Registrar prórroga · ${codigoIncidencia(incidencia.numeroreporte, incidencia.fechahoradeteccion)}`"
    :subtitulo="incidencia.objetoafectado"
    @cerrar="emit('cerrar')"
  >
    <div class="pila">
      <p v-if="errorForm" class="aviso error" role="alert">
        <Icono nombre="incidencia" :tam="16" /><span>{{ errorForm }}</span>
      </p>

      <p class="aviso alerta">
        <Icono nombre="prorroga" :tam="16" />
        <span>
          <b>Registro inmutable (REQ-B-08):</b> el número de prórroga se asigna automáticamente de forma correlativa, la fecha estimada original se preserva intacta y una vez guardada la prórroga no podrá modificarse ni eliminarse.
        </span>
      </p>

      <div class="fechas-ref">
        <div class="ref-item">
          <small class="tenue">Fecha estimada original</small>
          <strong>{{ fechaHora(incidencia.fechaestimadaresolucion) }}</strong>
        </div>
        <div class="ref-item actual">
          <small class="tenue">Fecha resolución vigente ({{ incidencia.cantidadprorrogas ?? 0 }} prórrogas)</small>
          <strong>{{ fechaHora(incidencia.fecharesolucionvigente) }}</strong>
        </div>
      </div>

      <div class="campo">
        <label>Nueva fecha y hora de resolución <span class="req">*</span></label>
        <input v-model="form.nuevaFechaResolucion" type="datetime-local" required />
        <span class="ayuda">Debe ser estrictamente posterior a {{ fechaHora(incidencia.fecharesolucionvigente) }}.</span>
      </div>

      <div class="campo">
        <label>Justificación oficial de la prórroga <span class="req">*</span></label>
        <textarea
          v-model="form.justificacion"
          rows="3"
          maxlength="500"
          placeholder="Ej. Demora en el suministro de material de señalización y reparación estructural del tramo…"
          required
        />
        <span class="ayuda">{{ form.justificacion.trim().length }} / 500 caracteres</span>
      </div>

      <section class="reglas-box">
        <span class="etq">Validación previa</span>
        <ul class="reglas">
          <li v-for="r in reglas" :key="r.cod" :class="{ ok: r.ok }">
            <span class="ico-r"><Icono :nombre="r.ok ? 'check' : 'x'" :tam="11" :grosor="3" /></span>
            <b>{{ r.cod }}</b> {{ r.texto }}
          </li>
        </ul>
      </section>
    </div>

    <template #pie>
      <button type="button" class="boton secundario" :disabled="guardando" @click="emit('cerrar')">Cancelar</button>
      <button type="button" class="boton" :disabled="guardando || !valido" @click="guardar">
        <Icono nombre="prorroga" :tam="15" />{{ guardando ? 'Guardando…' : 'Registrar prórroga' }}
      </button>
    </template>
  </Modal>
</template>

<style scoped>
.fechas-ref { display: grid; grid-template-columns: repeat(auto-fit, minmax(220px, 1fr)); gap: 10px; }
.ref-item { padding: 10px 12px; border: 1px solid var(--borde); border-radius: 8px; background: #f8f9fc; display: flex; flex-direction: column; gap: 3px; }
.ref-item.actual { background: #eff6ff; border-color: #bfdbfe; }
.reglas-box { padding: 10px 12px; border: 1px solid var(--borde); border-radius: 10px; background: #fafbfe; }
.reglas { list-style: none; padding: 0; margin: 8px 0 0; display: flex; flex-direction: column; gap: 6px; font-size: 12px; color: var(--tenue); }
.reglas li { display: flex; align-items: center; gap: 7px; }
.ico-r { width: 16px; height: 16px; border-radius: 50%; display: grid; place-items: center; color: #fff; background: #dc2626; flex-shrink: 0; }
.reglas li.ok .ico-r { background: #16a34a; }
.reglas li.ok { color: var(--texto-2); }
.reglas b { color: var(--texto); }
</style>
