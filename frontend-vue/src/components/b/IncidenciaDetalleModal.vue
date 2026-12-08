<script setup lang="ts">
// M-43 / M-44 (REQ-B-07 / REQ-B-08) · Ficha detallada de incidencia e historial inmutable de prórrogas · Autoría: Aaron Rojas
import { computed, onMounted, ref, watch } from 'vue'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { fechaHora } from '@/lib/formato'
import type { Columna } from '@/config/reportes'
import {
  codigoIncidencia, estadoVencimiento, etiquetaEstatusIncidencia, etiquetaSeveridad,
  etiquetaTipoActorCorto, tonoEstatusIncidencia, tonoSeveridad,
  type Fila, type IncidenciaDetalle,
} from '@/lib/moduloB'
import Modal from '@/components/Modal.vue'
import TablaDatos from '@/components/TablaDatos.vue'
import Icono from '@/components/Icono.vue'

const props = defineProps<{
  numeroReporte: number
}>()

const emit = defineEmits<{
  cerrar: []
  confirmar: [inc: IncidenciaDetalle]
  descartar: [inc: IncidenciaDetalle]
  prorrogar: [inc: IncidenciaDetalle]
  cerrarIncidencia: [inc: IncidenciaDetalle]
}>()

const detalle = ref<IncidenciaDetalle | null>(null)
const cargando = ref(false)
const error = ref('')

const esFuncionario = computed(() => sesion.usuario?.tipoActor === 'funcionario')
const esMiGestion = computed(() =>
  esFuncionario.value &&
  !!detalle.value?.cedulafuncionario &&
  detalle.value.cedulafuncionario === sesion.usuario?.identificador,
)

const colsProrrogas: Columna[] = [
  { clave: 'numeroprorroga', titulo: 'Prórroga #', tipo: 'numero' },
  { clave: 'nuevafecharesolucion', titulo: 'Nueva fecha resolución', tipo: 'fechahora' },
  { clave: 'justificacion', titulo: 'Justificación oficial' },
]

const filasProrrogas = computed<Fila[]>(() => (detalle.value?.prorrogas ?? []).map((p) => ({ ...p })))

const vencimiento = computed(() =>
  detalle.value ? estadoVencimiento(detalle.value.fecharesolucionvigente, detalle.value.estatus) : null,
)

async function cargar() {
  cargando.value = true
  error.value = ''
  try {
    detalle.value = (await http.get(`/b/incidencias/${props.numeroReporte}`)).data
  } catch (e) {
    error.value = mensajeError(e)
  } finally {
    cargando.value = false
  }
}

watch(() => props.numeroReporte, cargar)
onMounted(cargar)
</script>

<template>
  <Modal
    :ancho="860"
    :titulo="detalle ? `Incidencia ${codigoIncidencia(detalle.numeroreporte, detalle.fechahoradeteccion)} (#${detalle.numeroreporte})` : `Incidencia #${numeroReporte}`"
    :subtitulo="detalle ? `${detalle.tipoobjeto === 'hito' ? 'Hito turístico' : 'Tramo vial'} · ${detalle.objetoafectado}` : 'Consultando detalle y prórrogas…'"
    @cerrar="emit('cerrar')"
  >
    <p v-if="cargando" class="cargando">Cargando ficha completa de la incidencia…</p>
    <p v-else-if="error" class="aviso error" role="alert">
      <Icono nombre="incidencia" :tam="16" /><span>{{ error }}</span>
    </p>

    <div v-else-if="detalle" class="pila">
      <!-- Encabezado con badges de estado y severidad -->
      <div class="fila envolver entre cabecera-det">
        <div class="fila envolver">
          <span class="chip punto" :class="tonoEstatusIncidencia(detalle.estatus)">
            {{ etiquetaEstatusIncidencia(detalle.estatus) }}
          </span>
          <span class="chip punto" :class="tonoSeveridad(detalle.severidad)">
            Severidad {{ etiquetaSeveridad(detalle.severidad) }}
          </span>
          <span class="chip borde">
            <Icono :nombre="detalle.tipoobjeto === 'hito' ? 'hito' : 'tramo'" :tam="12" />
            {{ detalle.tipoobjeto === 'hito' ? 'Hito turístico' : 'Tramo vial' }}
          </span>
          <span v-if="Number(detalle.cantidadprorrogas ?? 0) > 0" class="chip azul">
            {{ detalle.cantidadprorrogas }} prórroga{{ Number(detalle.cantidadprorrogas) > 1 ? 's' : '' }}
          </span>
        </div>
        <span v-if="vencimiento && detalle.estatus === 'activo'" class="chip" :class="vencimiento.urgente ? 'rojo' : 'cielo'">
          <Icono nombre="reloj" :tam="12" />{{ vencimiento.texto }}
        </span>
      </div>

      <!-- Narrativa -->
      <section class="bloque-det">
        <span class="etq">Narrativa del reporte</span>
        <p class="narrativa">{{ detalle.narrativa }}</p>
      </section>

      <!-- Grid de metadatos: Objeto afectado + Actores -->
      <div class="grid-meta">
        <section class="bloque-det">
          <span class="etq">Objeto afectado (RR-B-02)</span>
          <template v-if="detalle.tipoobjeto === 'hito'">
            <strong class="valor-p">{{ detalle.nombrehito }}</strong>
            <small class="tenue">
              Parroquia {{ detalle.parroquiahito }} · Municipio {{ detalle.municipiohito }} · Estado {{ detalle.estadohito }}
            </small>
          </template>
          <template v-else>
            <strong class="valor-p">{{ detalle.nombrevia ?? detalle.codigovia }} · Tramo #{{ detalle.numerotramo }}</strong>
            <small class="mono tenue">Código vía: {{ detalle.codigovia }}</small>
          </template>
        </section>

        <section class="bloque-det">
          <span class="etq">Reportante y gestión (RR-B-10 / RR-B-11)</span>
          <div class="linea-kv">
            <span class="tenue">Reportado por:</span>
            <span><b>{{ detalle.nombrereportante ?? `Usuario #${detalle.idusuarioreporta}` }}</b> ({{ etiquetaTipoActorCorto(detalle.tiporeportante) }})</span>
          </div>
          <div class="linea-kv">
            <span class="tenue">Funcionario gestor:</span>
            <span v-if="detalle.cedulafuncionario">
              <b>{{ detalle.nombregestor ?? detalle.cedulafuncionario }}</b>
              <span class="mono tenue"> ({{ detalle.cedulafuncionario }})</span>
            </span>
            <span v-else class="tenue">Sin asignar (estatus preliminar o visibilidad restringida)</span>
          </div>
        </section>
      </div>

      <!-- Línea temporal (RR-B-12 / RE-18) -->
      <section class="bloque-det">
        <span class="etq">Línea temporal y plazos (RR-B-12 / RE-18)</span>
        <div class="crono">
          <div class="hito-tiempo">
            <small class="tenue">Detección</small>
            <strong>{{ fechaHora(detalle.fechahoradeteccion) }}</strong>
          </div>
          <div class="hito-tiempo">
            <small class="tenue">Validación (GESTIONA)</small>
            <strong>{{ detalle.fechahoravalidacion ? fechaHora(detalle.fechahoravalidacion) : 'Pendiente' }}</strong>
          </div>
          <div class="hito-tiempo">
            <small class="tenue">Estimada original</small>
            <strong>{{ fechaHora(detalle.fechaestimadaresolucion) }}</strong>
          </div>
          <div class="hito-tiempo" :class="{ destacado: Number(detalle.cantidadprorrogas ?? 0) > 0 }">
            <small class="tenue">Resolución vigente</small>
            <strong>{{ fechaHora(detalle.fecharesolucionvigente) }}</strong>
          </div>
          <div class="hito-tiempo">
            <small class="tenue">Cierre / Resolución</small>
            <strong>{{ detalle.fechahoracierre ? fechaHora(detalle.fechahoracierre) : 'Abierta' }}</strong>
          </div>
        </div>
      </section>

      <!-- Historial inmutable de prórrogas (M-44 · REQ-B-08) -->
      <section class="pila">
        <div class="fila entre envolver">
          <div>
            <h3><Icono nombre="prorroga" :tam="15" /> Historial de prórrogas (M-44 · REQ-B-08)</h3>
            <small class="tenue">
              Cada prórroga es inmutable (no admite edición ni borrado) y conserva intacta la fecha estimada original (<code>RE-18</code>).
            </small>
          </div>
          <button
            v-if="esMiGestion && detalle.estatus === 'activo'"
            type="button"
            class="boton secundario"
            @click="emit('prorrogar', detalle)"
          >
            <Icono nombre="prorroga" :tam="14" />Registrar prórroga
          </button>
        </div>

        <TablaDatos
          :filas="filasProrrogas"
          :columnas="colsProrrogas"
          :por-pagina="10"
          :titulo="`Incidencia_${detalle.numeroreporte}_prorrogas`"
        />
      </section>
    </div>

    <template #pie>
      <template v-if="detalle && esFuncionario">
        <template v-if="detalle.estatus === 'preliminar'">
          <button type="button" class="boton peligro" @click="emit('descartar', detalle)">
            <Icono nombre="x" :tam="14" />Descartar reporte
          </button>
          <button type="button" class="boton verde" @click="emit('confirmar', detalle)">
            <Icono nombre="check" :tam="14" />Confirmar y activar
          </button>
        </template>
        <template v-else-if="detalle.estatus === 'activo' && esMiGestion">
          <button type="button" class="boton secundario" @click="emit('prorrogar', detalle)">
            <Icono nombre="prorroga" :tam="14" />Prórroga
          </button>
          <button type="button" class="boton verde" @click="emit('cerrarIncidencia', detalle)">
            <Icono nombre="check" :tam="14" />Cerrar incidencia
          </button>
        </template>
      </template>
      <button type="button" class="boton secundario" @click="emit('cerrar')">Cerrar ventana</button>
    </template>
  </Modal>
</template>

<style scoped>
.cabecera-det { padding-bottom: 8px; border-bottom: 1px solid var(--borde); }
.bloque-det { padding: 12px; border: 1px solid var(--borde); border-radius: 10px; background: #fafbfe; display: flex; flex-direction: column; gap: 5px; }
.narrativa { font-size: 13.5px; color: var(--texto); white-space: pre-wrap; }
.grid-meta { display: grid; grid-template-columns: repeat(auto-fit, minmax(280px, 1fr)); gap: 12px; }
.valor-p { font-size: 14px; color: var(--texto); }
.linea-kv { display: flex; flex-wrap: wrap; gap: 6px; font-size: 12.5px; }
.crono { display: grid; grid-template-columns: repeat(auto-fit, minmax(140px, 1fr)); gap: 8px; margin-top: 4px; }
.hito-tiempo { background: #fff; border: 1px solid var(--borde); border-radius: 8px; padding: 8px 10px; display: flex; flex-direction: column; gap: 2px; }
.hito-tiempo strong { font-size: 12.5px; }
.hito-tiempo.destacado { border-color: #93c5fd; background: #eff6ff; }
</style>
