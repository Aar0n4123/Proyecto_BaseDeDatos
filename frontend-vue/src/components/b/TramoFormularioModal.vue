<script setup lang="ts">
// M-38 (REQ-B-01) · Crear / Editar Tramo (B-08 / B-09) con modos permitidos y desnivel derivado (RE-27) · Autoría: Aaron Rojas
import { computed, onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { numero } from '@/lib/formato'
import {
  desnivelTexto, haversineMetros,
  type CatalogosB, type NodoVial, type TramoRed, type ViaResumen,
} from '@/lib/moduloB'
import Modal from '@/components/Modal.vue'
import Icono from '@/components/Icono.vue'

const props = defineProps<{
  tramoEditar?: TramoRed | null
  codigoViaInicial?: string
  catalogos: CatalogosB | null
  vias: ViaResumen[]
  nodos: NodoVial[]
}>()

const emit = defineEmits<{
  cerrar: []
  guardado: [codigoVia: string, numeroTramo: number]
}>()

const esEdicion = computed(() => !!props.tramoEditar)
const cargando = ref(false)
const guardando = ref(false)
const errorForm = ref('')

const estadosTramo = computed(() => props.catalogos?.estadosTramo ?? ['habilitado', 'cierre parcial', 'cierre total'])
const trazadosTramo = computed(() => props.catalogos?.trazadosTramo ?? ['a nivel', 'rampa', 'escalinata', 'elevado'])
const modosTransporte = computed(() => props.catalogos?.modosTransporte ?? ['a pie', 'bicicleta', 'transporte público', 'vehículo adaptado'])

const mapaNodos = computed(() => {
  const m = new Map<string, NodoVial>()
  for (const n of props.nodos) m.set(n.codigonodo, n)
  return m
})

const form = reactive({
  codigoVia: props.tramoEditar?.codigovia ?? props.codigoViaInicial ?? props.vias[0]?.codigovia ?? '',
  numeroTramo: props.tramoEditar?.numerotramo ?? (null as number | null),
  longitud: props.tramoEditar ? Number(props.tramoEditar.longitud) : 250,
  estadoOperativo: props.tramoEditar?.estadooperativo ?? 'habilitado',
  trazado: props.tramoEditar?.trazado ?? 'a nivel',
  condicionTerreno: props.tramoEditar?.condicionterreno ?? '',
  codigoNodoInicio: props.tramoEditar?.codigonodoinicio ?? props.nodos[0]?.codigonodo ?? '',
  codigoNodoFin: props.tramoEditar?.codigonodofin ?? props.nodos[1]?.codigonodo ?? '',
  modosPermitidos: [] as string[],
})

const metricas = computed(() => {
  const ni = mapaNodos.value.get(form.codigoNodoInicio)
  const nf = mapaNodos.value.get(form.codigoNodoFin)
  if (!ni || !nf) return null
  const desnivel = Number(nf.elevacion) - Number(ni.elevacion)
  const pendiente = form.longitud > 0 ? (desnivel / form.longitud) * 100 : null
  const distGeo = haversineMetros(Number(ni.latitud), Number(ni.longitud), Number(nf.latitud), Number(nf.longitud))
  return { desnivel, pendiente, distGeo, elevIni: Number(ni.elevacion), elevFin: Number(nf.elevacion) }
})

const reglas = computed(() => [
  { cod: 'FK', texto: 'Vía seleccionada y condición de terreno descrita', ok: !!form.codigoVia && !!form.condicionTerreno.trim() },
  { cod: 'RD-05', texto: 'Longitud estrictamente mayor que 0 m', ok: Number.isFinite(form.longitud) && Number(form.longitud) > 0 },
  { cod: 'RR-B-06', texto: 'Nodo inicio distinto de nodo fin', ok: !!form.codigoNodoInicio && !!form.codigoNodoFin && form.codigoNodoInicio !== form.codigoNodoFin },
  { cod: 'RR-B-05b', texto: 'Al menos 1 modo de transporte permitido', ok: form.modosPermitidos.length >= 1 },
])

const valido = computed(() => reglas.value.every((r) => r.ok))

function aplicarDistanciaHaversine() {
  if (metricas.value && metricas.value.distGeo > 0) {
    form.longitud = metricas.value.distGeo
  }
}

async function inicializar() {
  if (!props.tramoEditar) {
    form.modosPermitidos = ['a pie']
    return
  }
  cargando.value = true
  try {
    const { data } = await http.get(
      `/b/red-vial/tramos/${encodeURIComponent(props.tramoEditar.codigovia)}/${props.tramoEditar.numerotramo}`,
    )
    if (Array.isArray(data?.modos)) {
      form.modosPermitidos = data.modos
    } else if (props.tramoEditar.modospermitidos) {
      form.modosPermitidos = props.tramoEditar.modospermitidos.split(',').map((s) => s.trim()).filter(Boolean)
    }
  } catch (e) {
    errorForm.value = mensajeError(e)
  } finally {
    cargando.value = false
  }
}

async function guardar() {
  if (!valido.value) return
  guardando.value = true
  errorForm.value = ''
  const codVia = form.codigoVia.trim().toUpperCase()
  const payload = {
    codigoVia: codVia,
    numeroTramo: form.numeroTramo ? Number(form.numeroTramo) : null,
    longitud: Number(form.longitud),
    estadoOperativo: form.estadoOperativo,
    trazado: form.trazado,
    condicionTerreno: form.condicionTerreno.trim(),
    codigoNodoInicio: form.codigoNodoInicio,
    codigoNodoFin: form.codigoNodoFin,
    modosPermitidos: form.modosPermitidos,
  }
  try {
    const resp = esEdicion.value
      ? await http.put(`/b/red-vial/tramos/${encodeURIComponent(codVia)}/${props.tramoEditar!.numerotramo}`, payload)
      : await http.post('/b/red-vial/tramos', payload)
    avisar(resp.data?.mensaje ?? 'Tramo guardado correctamente.')
    const numResult = Number(resp.data?.tramo?.numerotramo ?? form.numeroTramo ?? 1)
    emit('guardado', codVia, numResult)
  } catch (e) {
    errorForm.value = mensajeError(e)
  } finally {
    guardando.value = false
  }
}

onMounted(inicializar)
</script>

<template>
  <Modal
    :ancho="740"
    :titulo="esEdicion ? `Editar tramo ${form.codigoVia} #${tramoEditar?.numerotramo}` : 'Nuevo tramo vial (REQ-B-01 · M-38)'"
    subtitulo="Conexión dirigida entre dos nodos viales con modos permitidos (RR-B-05 b / RR-B-06 / RE-27)"
    @cerrar="emit('cerrar')"
  >
    <p v-if="cargando" class="cargando">Cargando modos permitidos del tramo…</p>
    <div v-else class="pila">
      <p v-if="errorForm" class="aviso error" role="alert">
        <Icono nombre="incidencia" :tam="16" /><span>{{ errorForm }}</span>
      </p>

      <div class="fila-campos">
        <div class="campo">
          <label>Vía <span class="req">*</span></label>
          <select v-model="form.codigoVia" :disabled="esEdicion" required>
            <option value="" disabled>Selecciona vía…</option>
            <option v-for="v in vias" :key="v.codigovia" :value="v.codigovia">
              {{ v.codigovia }} · {{ v.nombre }} ({{ v.tipo }})
            </option>
          </select>
        </div>

        <div class="campo">
          <label>Número de tramo</label>
          <input
            v-model.number="form.numeroTramo"
            type="number"
            min="1"
            :disabled="esEdicion"
            placeholder="Automático (siguiente correlativo)"
          />
          <span v-if="!esEdicion" class="ayuda">Déjalo vacío para asignar el siguiente correlativo.</span>
        </div>
      </div>

      <div class="fila-campos">
        <div class="campo">
          <label>Nodo de inicio <span class="req">*</span></label>
          <select v-model="form.codigoNodoInicio" required>
            <option value="" disabled>Selecciona nodo…</option>
            <option v-for="n in nodos" :key="n.codigonodo" :value="n.codigonodo">
              {{ n.codigonodo }} · {{ numero(n.elevacion, 1) }} msnm
            </option>
          </select>
        </div>

        <div class="campo">
          <label>Nodo de fin <span class="req">*</span></label>
          <select v-model="form.codigoNodoFin" required>
            <option value="" disabled>Selecciona nodo…</option>
            <option v-for="n in nodos" :key="n.codigonodo" :value="n.codigonodo">
              {{ n.codigonodo }} · {{ numero(n.elevacion, 1) }} msnm
            </option>
          </select>
        </div>

        <div class="campo">
          <label>Longitud (metros) <span class="req">*</span></label>
          <div class="fila sin-salto">
            <input v-model.number="form.longitud" type="number" step="0.01" min="0.01" required />
            <button
              type="button"
              class="boton secundario peq-btn"
              title="Usar distancia Haversine entre los nodos"
              :disabled="!metricas || metricas.distGeo <= 0"
              @click="aplicarDistanciaHaversine"
            >
              <Icono nombre="ubicacion" :tam="13" />
            </button>
          </div>
          <span v-if="metricas && metricas.distGeo > 0" class="ayuda">
            Haversine: {{ numero(metricas.distGeo, 1) }} m
          </span>
        </div>
      </div>

      <!-- Vista previa de atributos derivados (RE-27 / D-10) -->
      <div v-if="metricas" class="preview-re27 fila envolver">
        <span class="chip azul">Elevación: {{ numero(metricas.elevIni, 1) }} → {{ numero(metricas.elevFin, 1) }} msnm</span>
        <span class="chip" :class="metricas.desnivel > 0 ? 'naranja' : metricas.desnivel < 0 ? 'cielo' : 'verde'">
          Desnivel derivado (RE-27): {{ desnivelTexto(metricas.desnivel) }}
        </span>
        <span v-if="metricas.pendiente !== null" class="chip borde">
          Pendiente: {{ numero(metricas.pendiente, 2) }}%
        </span>
      </div>

      <div class="fila-campos">
        <div class="campo">
          <label>Estado operativo <span class="req">*</span></label>
          <select v-model="form.estadoOperativo" required>
            <option v-for="e in estadosTramo" :key="e" :value="e">{{ e }}</option>
          </select>
        </div>

        <div class="campo">
          <label>Trazado <span class="req">*</span></label>
          <select v-model="form.trazado" required>
            <option v-for="tr in trazadosTramo" :key="tr" :value="tr">{{ tr }}</option>
          </select>
        </div>

        <div class="campo">
          <label>Condición del terreno <span class="req">*</span></label>
          <input v-model="form.condicionTerreno" maxlength="60" placeholder="Ej. Asfalto liso, concreto, sendero compactado" required />
        </div>
      </div>

      <p v-if="form.estadoOperativo === 'cierre total'" class="aviso alerta">
        <Icono nombre="incidencia" :tam="16" />
        <span>
          Atención (<code>RR-B-14 a</code>): si este tramo es el único acceso transitable de una parada en estado <b>activa</b>,
          PostgreSQL bloqueará el cierre total hasta que la parada pase a «en mantenimiento» o «fuera de servicio».
        </span>
      </p>

      <div class="caja-checks">
        <span class="etq">Modos de transporte permitidos <span class="req">*</span> (mín. 1 · <code>RR-B-05 b</code>)</span>
        <div class="fila envolver checks">
          <label v-for="m in modosTransporte" :key="m" class="casilla">
            <input v-model="form.modosPermitidos" type="checkbox" :value="m" />
            {{ m }}
          </label>
        </div>
      </div>

      <section class="reglas-box">
        <span class="etq">Verificación previa de reglas</span>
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
      <button type="button" class="boton" :disabled="guardando || cargando || !valido" @click="guardar">
        <Icono nombre="check" :tam="15" />{{ guardando ? 'Guardando…' : esEdicion ? 'Guardar cambios' : 'Registrar tramo' }}
      </button>
    </template>
  </Modal>
</template>

<style scoped>
.sin-salto { gap: 6px; }
.peq-btn { padding: 8px 10px; }
.preview-re27 { padding: 9px 12px; background: #f3f6fd; border: 1px solid #dce5fa; border-radius: 10px; gap: 8px; }
.caja-checks { display: flex; flex-direction: column; gap: 8px; padding: 12px; background: #f8f9fc; border: 1px solid var(--borde); border-radius: 10px; }
.checks { gap: 10px 16px; }
.reglas-box { padding: 10px 12px; border: 1px solid var(--borde); border-radius: 10px; background: #fafbfe; }
.reglas { list-style: none; padding: 0; margin: 8px 0 0; display: grid; grid-template-columns: repeat(auto-fit, minmax(240px, 1fr)); gap: 6px 12px; font-size: 12px; color: var(--tenue); }
.reglas li { display: flex; align-items: center; gap: 7px; }
.ico-r { width: 16px; height: 16px; border-radius: 50%; display: grid; place-items: center; color: #fff; background: #dc2626; flex-shrink: 0; }
.reglas li.ok .ico-r { background: #16a34a; }
.reglas li.ok { color: var(--texto-2); }
.reglas b { color: var(--texto); }
</style>
