<script setup lang="ts">
// M-43 (REQ-B-06) · Reportar nueva incidencia sobre hito turístico o tramo vial · Autoría: Aaron Rojas
// Respeta RR-B-02 (exclusividad hito O tramo), RR-B-10 (visitante, guía o funcionario),
// RR-B-11 a (nace 'preliminar' para visitante/guía y 'activo' gestionada por sí mismo para funcionario)
// y chk_incidencia_fechas (FechaEstimadaResolucion >= FechaHoraDeteccion).
import { computed, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { avisar } from '@/stores/ui'
import { aFecha } from '@/lib/formato'
import {
  aInputDateTimeLocal, aIsoLocalDateTime, claveHito, claveTramo, parseClaveHito, tonoEstadoTramo,
  type CatalogosB, type HitoCat, type TramoRed,
} from '@/lib/moduloB'
import Modal from '@/components/Modal.vue'
import Icono from '@/components/Icono.vue'

const props = defineProps<{
  catalogos: CatalogosB | null
  tramos: TramoRed[]
}>()

const emit = defineEmits<{
  cerrar: []
  creada: [numeroReporte: number]
}>()

const esFuncionario = computed(() => sesion.usuario?.tipoActor === 'funcionario')
const guardando = ref(false)
const errorForm = ref('')

const ahora = new Date()
const enTresDias = new Date(ahora.getTime() + 3 * 24 * 60 * 60 * 1000)

const form = reactive({
  tipoObjeto: 'tramo' as 'hito' | 'tramo',
  estadoFiltro: '',
  busquedaObjeto: '',
  hitoClave: '',
  tramoClave: '',
  severidad: 'medio',
  fechaHoraDeteccion: aInputDateTimeLocal(ahora),
  fechaEstimadaResolucion: aInputDateTimeLocal(enTresDias),
  narrativa: '',
})

const severidades = computed(() => props.catalogos?.severidadesIncidencia ?? ['bajo', 'medio', 'crítico'])

const hitosFiltrados = computed<HitoCat[]>(() => {
  const q = form.busquedaObjeto.trim().toLowerCase()
  return (props.catalogos?.hitos ?? []).filter((h) => {
    if (form.estadoFiltro && h.nombreestado !== form.estadoFiltro) return false
    if (!q) return true
    return `${h.nombrehito} ${h.nombreestado} ${h.nombremunicipio} ${h.nombreparroquia} ${h.estadooperativo}`
      .toLowerCase()
      .includes(q)
  })
})

const tramosFiltrados = computed<TramoRed[]>(() => {
  const q = form.busquedaObjeto.trim().toLowerCase()
  if (!q) return props.tramos
  return props.tramos.filter((t) =>
    `${t.codigovia} ${t.nombrevia} ${t.numerotramo} ${t.estadooperativo} ${t.codigonodoinicio} ${t.codigonodofin}`
      .toLowerCase()
      .includes(q),
  )
})

const tramoElegido = computed(() =>
  props.tramos.find((t) => claveTramo(t.codigovia, t.numerotramo) === form.tramoClave) ?? null,
)

const hitoElegido = computed(() =>
  (props.catalogos?.hitos ?? []).find((h) => claveHito(h) === form.hitoClave) ?? null,
)

function cambiarTipo(tipo: 'hito' | 'tramo') {
  form.tipoObjeto = tipo
  form.busquedaObjeto = ''
  if (tipo === 'hito') form.tramoClave = ''
  else form.hitoClave = ''
}

const objetoValido = computed(() =>
  form.tipoObjeto === 'hito' ? !!parseClaveHito(form.hitoClave) : !!tramoElegido.value,
)

const fechasValidas = computed(() => {
  const d = aFecha(form.fechaHoraDeteccion)
  const e = aFecha(form.fechaEstimadaResolucion)
  if (!e) return false
  if (!d) return true
  return e.getTime() >= d.getTime()
})

const reglas = computed(() => [
  {
    cod: 'RR-B-02',
    texto:
      form.tipoObjeto === 'hito'
        ? 'Afecta exactamente un hito turístico seleccionado'
        : 'Afecta exactamente un tramo vial seleccionado',
    ok: objetoValido.value,
  },
  {
    cod: 'FECHAS',
    texto: 'Fecha estimada de resolución ≥ fecha de detección',
    ok: fechasValidas.value,
  },
  {
    cod: 'NARRATIVA',
    texto: 'Descripción clara de la incidencia (mínimo 10 caracteres)',
    ok: form.narrativa.trim().length >= 10,
  },
  {
    cod: 'RR-B-11',
    texto: esFuncionario.value
      ? 'Como funcionario, nace «activo» y bajo tu gestión inmediata'
      : 'Como visitante/guía, nace «preliminar» pendiente de validación',
    ok: true,
  },
])

const valido = computed(() => reglas.value.every((r) => r.ok))

async function enviar() {
  if (!valido.value) return
  guardando.value = true
  errorForm.value = ''

  const hitoParsed = form.tipoObjeto === 'hito' ? parseClaveHito(form.hitoClave) : null
  const tramo = form.tipoObjeto === 'tramo' ? tramoElegido.value : null

  const payload = {
    fechaHoraDeteccion: form.fechaHoraDeteccion ? aIsoLocalDateTime(form.fechaHoraDeteccion) : null,
    fechaEstimadaResolucion: aIsoLocalDateTime(form.fechaEstimadaResolucion),
    narrativa: form.narrativa.trim(),
    severidad: form.severidad,
    hito: hitoParsed,
    codigoVia: tramo ? tramo.codigovia : null,
    numeroTramo: tramo ? tramo.numerotramo : null,
  }

  try {
    const { data } = await http.post('/b/incidencias', payload)
    avisar(data?.mensaje ?? 'Incidencia reportada con éxito.')
    emit('creada', Number(data?.incidencia?.numeroreporte ?? 0))
  } catch (e) {
    errorForm.value = mensajeError(e)
  } finally {
    guardando.value = false
  }
}
</script>

<template>
  <Modal
    :ancho="800"
    titulo="Reportar incidencia (REQ-B-06 · M-43)"
    subtitulo="Registra una afectación en un hito turístico o en un tramo de la red vial (sin eliminación física)."
    @cerrar="emit('cerrar')"
  >
    <div class="pila">
      <p v-if="errorForm" class="aviso error" role="alert">
        <Icono nombre="incidencia" :tam="16" /><span>{{ errorForm }}</span>
      </p>

      <p class="aviso" :class="esFuncionario ? 'alerta' : 'info'">
        <Icono :nombre="esFuncionario ? 'incidencia' : 'info'" :tam="16" />
        <span v-if="esFuncionario">
          <b>Reporte de funcionario (RR-B-11 a):</b> la incidencia nacerá directamente en estatus <b>«activo»</b> (verificada) asignada a tu gestión en <code>GESTIONA</code> y notificará automáticamente a los funcionarios e instituciones (<code>VA-B-01</code>).
          Si seleccionas un tramo con severidad <b>«crítico»</b>, PostgreSQL actualizará automáticamente el tramo a <b>«cierre total»</b>.
        </span>
        <span v-else>
          <b>Reporte ciudadano (RR-B-10 / RR-B-11 a):</b> tu reporte quedará registrado en estatus <b>«preliminar»</b>; recibirás una notificación confirmando que está siendo verificado y se alertará automáticamente a los funcionarios e instituciones para su validación.
        </span>
      </p>

      <!-- Selección exclusiva: Hito O Tramo (RR-B-02) -->
      <div class="fila entre envolver">
        <div>
          <span class="etq">Objeto afectado (RR-B-02 · exclusivo) <span class="req">*</span></span>
          <small class="sub">Una incidencia afecta exactamente un hito turístico o un tramo vial, nunca ambos.</small>
        </div>
        <div class="segmento">
          <button type="button" :class="{ activo: form.tipoObjeto === 'tramo' }" @click="cambiarTipo('tramo')">
            <Icono nombre="tramo" :tam="14" />Tramo vial
          </button>
          <button type="button" :class="{ activo: form.tipoObjeto === 'hito' }" @click="cambiarTipo('hito')">
            <Icono nombre="hito" :tam="14" />Hito turístico
          </button>
        </div>
      </div>

      <!-- Selector de TRAMO -->
      <div v-if="form.tipoObjeto === 'tramo'" class="caja-objeto pila">
        <div class="fila-campos">
          <div class="campo">
            <label>Filtrar tramos</label>
            <input v-model="form.busquedaObjeto" placeholder="Buscar por código de vía, nombre, nodo o estado…" />
          </div>
          <div class="campo">
            <label>Tramo afectado <span class="req">*</span></label>
            <select v-model="form.tramoClave" required>
              <option value="">Selecciona un tramo ({{ tramosFiltrados.length }} disponibles)…</option>
              <option v-for="t in tramosFiltrados" :key="claveTramo(t.codigovia, t.numerotramo)" :value="claveTramo(t.codigovia, t.numerotramo)">
                {{ t.codigovia }} #{{ t.numerotramo }} · {{ t.nombrevia }} ({{ t.codigonodoinicio }}→{{ t.codigonodofin }}) [{{ t.estadooperativo }}]
              </option>
            </select>
          </div>
        </div>
        <div v-if="tramoElegido" class="fila envolver peq resumen-sel">
          <span class="mono fuerte">{{ tramoElegido.codigovia }} · Tramo #{{ tramoElegido.numerotramo }}</span>
          <span>{{ tramoElegido.nombrevia }} ({{ tramoElegido.tipovia }})</span>
          <span class="chip" :class="tonoEstadoTramo(tramoElegido.estadooperativo)">{{ tramoElegido.estadooperativo }}</span>
          <span class="tenue">Trazado: {{ tramoElegido.trazado }}</span>
        </div>
      </div>

      <!-- Selector de HITO -->
      <div v-else class="caja-objeto pila">
        <div class="fila-campos">
          <div class="campo">
            <label>Estado (filtro opcional)</label>
            <select v-model="form.estadoFiltro">
              <option value="">Todos los estados</option>
              <option v-for="est in catalogos?.estados ?? []" :key="est" :value="est">{{ est }}</option>
            </select>
          </div>
          <div class="campo">
            <label>Buscar hito</label>
            <input v-model="form.busquedaObjeto" placeholder="Nombre del hito, municipio o parroquia…" />
          </div>
        </div>
        <div class="campo">
          <label>Hito turístico afectado <span class="req">*</span></label>
          <select v-model="form.hitoClave" required>
            <option value="">Selecciona un hito ({{ hitosFiltrados.length }} disponibles)…</option>
            <option v-for="h in hitosFiltrados" :key="claveHito(h)" :value="claveHito(h)">
              {{ h.nombrehito }} — {{ h.nombreparroquia }}, {{ h.nombremunicipio }} ({{ h.nombreestado }}) [{{ h.estadooperativo }}]
            </option>
          </select>
        </div>
        <div v-if="hitoElegido" class="fila envolver peq resumen-sel">
          <span class="fuerte">{{ hitoElegido.nombrehito }}</span>
          <span class="tenue">{{ hitoElegido.nombreparroquia }}, {{ hitoElegido.nombremunicipio }}, {{ hitoElegido.nombreestado }}</span>
          <span class="chip azul">{{ hitoElegido.estadooperativo }}</span>
        </div>
      </div>

      <!-- Severidad y fechas -->
      <div class="fila-campos">
        <div class="campo">
          <label>Severidad <span class="req">*</span></label>
          <select v-model="form.severidad" required>
            <option v-for="s in severidades" :key="s" :value="s">{{ s }}</option>
          </select>
        </div>
        <div class="campo">
          <label>Fecha y hora de detección</label>
          <input v-model="form.fechaHoraDeteccion" type="datetime-local" />
          <span class="ayuda">Por defecto se usa la hora actual de Venezuela (UTC-4).</span>
        </div>
        <div class="campo">
          <label>Fecha estimada de resolución <span class="req">*</span></label>
          <input v-model="form.fechaEstimadaResolucion" type="datetime-local" required />
          <span class="ayuda">Se conserva como referencia original aunque luego haya prórrogas (RE-18).</span>
        </div>
      </div>

      <p v-if="form.tipoObjeto === 'tramo' && form.severidad === 'crítico'" class="aviso alerta">
        <Icono nombre="incidencia" :tam="16" />
        <span>
          <b>Severidad «crítico» en tramo vial:</b> al activarse esta incidencia, el tramo pasará automáticamente a <b>«cierre total»</b> y las paradas asociadas verán restringida su disponibilidad de transbordo (<code>RE-24</code>).
        </span>
      </p>

      <!-- Narrativa -->
      <div class="campo">
        <label>Narrativa / Descripción detallada <span class="req">*</span></label>
        <textarea
          v-model="form.narrativa"
          rows="3"
          maxlength="1000"
          placeholder="Describe qué ocurrió, ubicación exacta, afectación al paso o al acceso del visitante y cualquier detalle relevante…"
          required
        />
        <span class="ayuda">{{ form.narrativa.trim().length }} / 1000 caracteres</span>
      </div>

      <!-- Verificación previa -->
      <section class="reglas-box">
        <span class="etq">Verificación previa de reglas del modelo</span>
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
      <button type="button" class="boton" :disabled="guardando || !valido" @click="enviar">
        <Icono nombre="incidencia" :tam="15" />{{ guardando ? 'Registrando…' : 'Registrar incidencia' }}
      </button>
    </template>
  </Modal>
</template>

<style scoped>
.caja-objeto { padding: 12px; border: 1px solid var(--borde); border-radius: 10px; background: #f8f9fc; }
.resumen-sel { padding: 8px 10px; border-radius: 8px; background: #fff; border: 1px solid var(--borde); gap: 8px; }
.reglas-box { padding: 10px 12px; border: 1px solid var(--borde); border-radius: 10px; background: #fafbfe; }
.reglas { list-style: none; padding: 0; margin: 8px 0 0; display: grid; grid-template-columns: repeat(auto-fit, minmax(260px, 1fr)); gap: 6px 12px; font-size: 12px; color: var(--tenue); }
.reglas li { display: flex; align-items: center; gap: 7px; }
.ico-r { width: 16px; height: 16px; border-radius: 50%; display: grid; place-items: center; color: #fff; background: #dc2626; flex-shrink: 0; }
.reglas li.ok .ico-r { background: #16a34a; }
.reglas li.ok { color: var(--texto-2); }
.reglas b { color: var(--texto); }
</style>
