<script setup lang="ts">
// REQ-B-05 · Modal de edición atómica de etapas y tramos transitados (PUT /api/b/rutas/etapas) · Autoría: Aaron Rojas
import { onMounted, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import {
  claveHito, parseClaveHito,
  type CatalogosB, type EtapaForm, type ParadaResumen, type RutaClave, type TramoRed,
} from '@/lib/moduloB'
import Modal from '@/components/Modal.vue'
import Icono from '@/components/Icono.vue'
import EditorEtapasTramos from './EditorEtapasTramos.vue'

const props = defineProps<{
  clave: RutaClave
  catalogos: CatalogosB | null
  paradas: ParadaResumen[]
  tramos: TramoRed[]
}>()

const emit = defineEmits<{
  cerrar: []
  guardado: [clave: RutaClave]
}>()

const etapas = ref<EtapaForm[]>([])
const cargando = ref(true)
const guardando = ref(false)
const errorForm = ref('')
let seqUid = 1

async function cargar() {
  cargando.value = true
  errorForm.value = ''
  try {
    const { data } = await http.get('/b/rutas/etapas', { params: props.clave })
    etapas.value = (data ?? []).map((e: Record<string, unknown>, idx: number) => ({
      uid: ++seqUid,
      tipoPunto: e.tipopunto === 'parada' ? 'parada' : 'hito',
      hitoClave:
        e.nombrehito
          ? claveHito({
              nombreestado: String(e.estadohito),
              nombremunicipio: String(e.municipiohito),
              nombreparroquia: String(e.parroquiahito),
              nombrehito: String(e.nombrehito),
            })
          : '',
      codigoParada: e.codigoparada ? String(e.codigoparada) : '',
      tiempoTraslado: idx === 0 ? 0 : Number(e.tiempotraslado ?? 0),
      tiempoPermanencia: Number(e.tiempopermanencia ?? 0),
      tramos: ((e.tramos as Record<string, unknown>[]) ?? []).map((t) => ({
        codigoVia: String(t.codigovia),
        numeroTramo: Number(t.numerotramo),
      })),
    }))
  } catch (e) {
    errorForm.value = mensajeError(e)
  } finally {
    cargando.value = false
  }
}

async function guardar() {
  errorForm.value = ''
  guardando.value = true
  try {
    const payload = etapas.value.map((e, i) => ({
      numeroOrden: i + 1,
      tiempoTraslado: i === 0 ? 0 : Math.max(0, Number(e.tiempoTraslado) || 0),
      tiempoPermanencia: Math.max(0, Number(e.tiempoPermanencia) || 0),
      hito: e.tipoPunto === 'hito' ? parseClaveHito(e.hitoClave) : null,
      codigoParada: e.tipoPunto === 'parada' ? e.codigoParada || null : null,
      tramos: e.tramos.map((t, j) => ({
        codigoVia: t.codigoVia,
        numeroTramo: t.numeroTramo,
        secuencia: j + 1,
      })),
    }))

    const { data } = await http.put('/b/rutas/etapas', payload, { params: props.clave })
    avisar(data?.mensaje ?? 'Etapas actualizadas correctamente.')
    emit('guardado', props.clave)
  } catch (e) {
    errorForm.value = mensajeError(e)
  } finally {
    guardando.value = false
  }
}

onMounted(cargar)
</script>

<template>
  <Modal
    :ancho="960"
    :titulo="`Etapas y tramos (REQ-B-05) · ${clave.ruta}`"
    :subtitulo="`${clave.municipio}, ${clave.estado} · Reemplazo atómico en transacción`"
    @cerrar="emit('cerrar')"
  >
    <p v-if="cargando" class="cargando">Cargando etapas y tramos actuales…</p>
    <div v-else class="pila">
      <p class="aviso info peq">
        <Icono nombre="info" :tam="15" />
        <span>
          Los cambios se aplican en una única transacción verificando <b>RR-B-01</b> (hito o parada), <b>RR-B-04</b> (≥ 2 etapas),
          <b>RR-B-07</b> (orden sin huecos y traslado = 0 en etapa 1), <b>RR-B-08</b> (continuidad nodal), <b>RR-B-09</b> (origen)
          y <b>RR-C-06</b> (no retirar hitos usados por experiencias promocionales).
        </span>
      </p>

      <p v-if="errorForm" class="aviso error" role="alert">
        <Icono nombre="incidencia" :tam="16" /><span>{{ errorForm }}</span>
      </p>

      <EditorEtapasTramos
        v-model="etapas"
        :estado-ruta="clave.estado"
        :municipio-ruta="clave.municipio"
        :hitos="catalogos?.hitos ?? []"
        :paradas="paradas"
        :tramos="tramos"
      />
    </div>

    <template #pie>
      <button type="button" class="boton secundario" :disabled="guardando" @click="emit('cerrar')">Cancelar</button>
      <button type="button" class="boton" :disabled="guardando || cargando" @click="guardar">
        <Icono nombre="check" :tam="15" />{{ guardando ? 'Aplicando…' : 'Guardar etapas y tramos' }}
      </button>
    </template>
  </Modal>
</template>
