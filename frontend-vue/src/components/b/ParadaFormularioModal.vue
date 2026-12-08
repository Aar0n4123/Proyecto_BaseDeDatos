<script setup lang="ts">
// M-39 (REQ-B-02) · Crear / Editar Parada de Transporte (B-12) · Autoría: Aaron Rojas
// En alta incluye asociación obligatoria de >= 1 tramo (RR-B-05 c y RR-B-14 a) y opcionalmente hitos cercanos.
import { computed, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { hora, numero } from '@/lib/formato'
import {
  claveHito, claveTramo, EQUIPAMIENTO_PARADA, haversineMetros, parseClaveHito, tonoEstadoTramo,
  type CatalogosB, type HitoCat, type ParadaResumen, type TramoRed,
} from '@/lib/moduloB'
import Modal from '@/components/Modal.vue'
import Icono from '@/components/Icono.vue'

interface HitoInicialForm {
  clave: string
  estado: string
  municipio: string
  parroquia: string
  nombre: string
  distanciaCaminando: number
}

const props = defineProps<{
  paradaEditar?: ParadaResumen | null
  catalogos: CatalogosB | null
  tramos: TramoRed[]
}>()

const emit = defineEmits<{
  cerrar: []
  guardado: [codigoParada: string]
}>()

const esEdicion = computed(() => !!props.paradaEditar)
const guardando = ref(false)
const errorForm = ref('')

const modalidades = computed(() =>
  props.catalogos?.modalidadesParada ?? ['metro', 'autobús', 'embarcadero lacustre', 'embarcadero costero', 'teleférico'],
)
const accesibilidades = computed(() => props.catalogos?.nivelesAccesibilidad ?? ['alta', 'media', 'baja'])
const estadosParada = computed(() => props.catalogos?.estadosParada ?? ['activa', 'en mantenimiento', 'fuera de servicio'])

const form = reactive({
  codigoParada: props.paradaEditar?.codigoparada ?? '',
  nombre: props.paradaEditar?.nombre ?? '',
  modalidad: props.paradaEditar?.modalidad ?? 'autobús',
  tarifaBasica: props.paradaEditar ? Number(props.paradaEditar.tarifabasica) : 0.5,
  nivelAccesibilidad: props.paradaEditar?.nivelaccesibilidad ?? 'alta',
  estadoOperativo: props.paradaEditar?.estadooperativo ?? 'activa',
  frecuenciaPromedio: props.paradaEditar ? Number(props.paradaEditar.frecuenciapromedio ?? 10) : 10,
  aforoMaximo: props.paradaEditar ? Number(props.paradaEditar.aforomaximo ?? 80) : 80,
  latitud: props.paradaEditar ? Number(props.paradaEditar.latitud ?? 10.506093) : 10.506093,
  longitud: props.paradaEditar ? Number(props.paradaEditar.longitud ?? -66.914602) : -66.914602,
  elevacion: props.paradaEditar ? Number(props.paradaEditar.elevacion ?? 900) : 900,
  horaApertura: props.paradaEditar?.horaapertura ? hora(props.paradaEditar.horaapertura) : '05:30',
  horaCierre: props.paradaEditar?.horacierre ? hora(props.paradaEditar.horacierre) : '22:00',
  techo: Boolean(props.paradaEditar?.techo),
  iluminacion: Boolean(props.paradaEditar?.iluminacion ?? true),
  taquilla: Boolean(props.paradaEditar?.taquilla),
  vigilancia: Boolean(props.paradaEditar?.vigilancia),
  estacionamiento: Boolean(props.paradaEditar?.estacionamiento),
  bicicletero: Boolean(props.paradaEditar?.bicicletero),
})

// Selección de tramos iniciales (solo en alta; en edición se gestionan en ParadaVinculosModal)
const busquedaTramo = ref('')
const tramosSeleccionados = ref<string[]>([])

const mapaTramos = computed(() => {
  const m = new Map<string, TramoRed>()
  for (const t of props.tramos) m.set(claveTramo(t.codigovia, t.numerotramo), t)
  return m
})

const tramosFiltrados = computed(() => {
  const q = busquedaTramo.value.trim().toLowerCase()
  if (!q) return props.tramos
  return props.tramos.filter((t) =>
    `${t.codigovia} ${t.nombrevia} ${t.numerotramo} ${t.estadooperativo} ${t.codigonodoinicio} ${t.codigonodofin}`
      .toLowerCase()
      .includes(q),
  )
})

const tramosElegidosObj = computed(() =>
  tramosSeleccionados.value.map((k) => mapaTramos.value.get(k)).filter((t): t is TramoRed => !!t),
)

// Hitos cercanos opcionales en alta
const hitoSel = ref('')
const distanciaHito = ref(150)
const hitosCercanos = ref<HitoInicialForm[]>([])

const hitosDisponibles = computed<HitoCat[]>(() => props.catalogos?.hitos ?? [])

function sugerirDistanciaHito() {
  const h = hitosDisponibles.value.find((x) => claveHito(x) === hitoSel.value)
  if (!h) return
  distanciaHito.value = haversineMetros(Number(form.latitud), Number(form.longitud), Number(h.latitud), Number(h.longitud))
}

function agregarHitoCercano() {
  if (!hitoSel.value || distanciaHito.value < 0) return
  if (hitosCercanos.value.some((x) => x.clave === hitoSel.value)) return
  const parsed = parseClaveHito(hitoSel.value)
  if (!parsed) return
  hitosCercanos.value.push({
    clave: hitoSel.value,
    ...parsed,
    distanciaCaminando: Number(distanciaHito.value),
  })
  hitoSel.value = ''
}

function quitarHitoCercano(clave: string) {
  hitosCercanos.value = hitosCercanos.value.filter((x) => x.clave !== clave)
}

const horarioValido = computed(() => !!form.horaApertura && !!form.horaCierre && form.horaApertura < form.horaCierre)

const tieneTramoTransitable = computed(() =>
  tramosElegidosObj.value.some((t) => t.estadooperativo !== 'cierre total'),
)

const reglas = computed(() => {
  const base = [
    { cod: 'PK', texto: 'Código y nombre de parada completos', ok: form.codigoParada.trim().length > 0 && form.nombre.trim().length > 0 },
    { cod: 'RR-B-15', texto: 'HoraApertura estrictamente menor que HoraCierre', ok: horarioValido.value },
    {
      cod: 'RD-09/10',
      texto: 'Tarifa ≥ 0, frecuencia > 0 min, aforo > 0 y elevación ≥ 0',
      ok:
        Number.isFinite(form.tarifaBasica) && form.tarifaBasica >= 0 &&
        Number.isFinite(form.frecuenciaPromedio) && form.frecuenciaPromedio > 0 &&
        Number.isFinite(form.aforoMaximo) && form.aforoMaximo > 0 &&
        Number.isFinite(form.elevacion) && form.elevacion >= 0,
    },
    {
      cod: 'COORD',
      texto: 'Latitud (−90..90) y longitud (−180..180) válidas',
      ok:
        Number.isFinite(form.latitud) && form.latitud >= -90 && form.latitud <= 90 &&
        Number.isFinite(form.longitud) && form.longitud >= -180 && form.longitud <= 180,
    },
  ]
  if (!esEdicion.value) {
    base.push({
      cod: 'RR-B-05c',
      texto: 'Al menos 1 tramo asociado en asociada_a',
      ok: tramosSeleccionados.value.length >= 1,
    })
    if (form.estadoOperativo === 'activa') {
      base.push({
        cod: 'RR-B-14a',
        texto: 'Parada activa posee ≥ 1 tramo sin «cierre total»',
        ok: tieneTramoTransitable.value,
      })
    }
  }
  return base
})

const valido = computed(() => reglas.value.every((r) => r.ok))

async function guardar() {
  if (!valido.value) return
  guardando.value = true
  errorForm.value = ''
  const cod = form.codigoParada.trim().toUpperCase()

  const payload = {
    codigoParada: cod,
    nombre: form.nombre.trim(),
    modalidad: form.modalidad,
    tarifaBasica: Number(form.tarifaBasica),
    nivelAccesibilidad: form.nivelAccesibilidad,
    estadoOperativo: form.estadoOperativo,
    frecuenciaPromedio: Math.round(Number(form.frecuenciaPromedio)),
    aforoMaximo: Math.round(Number(form.aforoMaximo)),
    latitud: Number(form.latitud),
    longitud: Number(form.longitud),
    elevacion: Number(form.elevacion),
    horaApertura: form.horaApertura,
    horaCierre: form.horaCierre,
    techo: form.techo,
    iluminacion: form.iluminacion,
    taquilla: form.taquilla,
    vigilancia: form.vigilancia,
    estacionamiento: form.estacionamiento,
    bicicletero: form.bicicletero,
    tramosAsociados: esEdicion.value
      ? null
      : tramosElegidosObj.value.map((t) => ({ codigoVia: t.codigovia, numeroTramo: t.numerotramo })),
    hitosCercanos: esEdicion.value
      ? null
      : hitosCercanos.value.map((h) => ({
          estado: h.estado,
          municipio: h.municipio,
          parroquia: h.parroquia,
          nombre: h.nombre,
          distanciaCaminando: h.distanciaCaminando,
        })),
  }

  try {
    const resp = esEdicion.value
      ? await http.put(`/b/paradas/${encodeURIComponent(cod)}`, payload)
      : await http.post('/b/paradas', payload)
    avisar(resp.data?.mensaje ?? `Parada ${cod} guardada.`)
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
    :ancho="esEdicion ? 780 : 900"
    :titulo="esEdicion ? `Editar parada ${form.codigoParada}` : 'Nueva parada de transporte (REQ-B-02 · M-39)'"
    :subtitulo="esEdicion ? 'Actualiza datos operativos, ubicación 3D, horario y equipamiento (los vínculos se gestionan en su modal dedicado)' : 'Registro transaccional de parada con sus tramos asociados (RR-B-05 c / RR-B-14 a) e hitos cercanos'"
    @cerrar="emit('cerrar')"
  >
    <div class="pila">
      <p v-if="errorForm" class="aviso error" role="alert">
        <Icono nombre="incidencia" :tam="16" /><span>{{ errorForm }}</span>
      </p>

      <!-- Identificación y operación -->
      <div class="fila-campos">
        <div class="campo">
          <label>Código de parada <span class="req">*</span></label>
          <input v-model="form.codigoParada" :disabled="esEdicion" maxlength="20" placeholder="Ej. PAR-CCS-10" class="mono" required />
        </div>

        <div class="campo">
          <label>Modalidad <span class="req">*</span></label>
          <select v-model="form.modalidad" required>
            <option v-for="m in modalidades" :key="m" :value="m">{{ m }}</option>
          </select>
        </div>

        <div class="campo">
          <label>Estado operativo <span class="req">*</span></label>
          <select v-model="form.estadoOperativo" required>
            <option v-for="e in estadosParada" :key="e" :value="e">{{ e }}</option>
          </select>
        </div>

        <div class="campo">
          <label>Nivel de accesibilidad <span class="req">*</span></label>
          <select v-model="form.nivelAccesibilidad" required>
            <option v-for="a in accesibilidades" :key="a" :value="a">{{ a }}</option>
          </select>
        </div>
      </div>

      <div class="campo">
        <label>Nombre de la parada <span class="req">*</span></label>
        <input v-model="form.nombre" maxlength="120" placeholder="Ej. Estación Metro Bellas Artes" required />
      </div>

      <!-- Tarifa, frecuencia, aforo y horario -->
      <div class="fila-campos">
        <div class="campo">
          <label>Tarifa básica (USD) <span class="req">*</span></label>
          <input v-model.number="form.tarifaBasica" type="number" step="0.01" min="0" required />
        </div>

        <div class="campo">
          <label>Frecuencia promedio (min) <span class="req">*</span></label>
          <input v-model.number="form.frecuenciaPromedio" type="number" min="1" required />
        </div>

        <div class="campo">
          <label>Aforo máximo (personas) <span class="req">*</span></label>
          <input v-model.number="form.aforoMaximo" type="number" min="1" required />
        </div>

        <div class="campo">
          <label>Hora apertura <span class="req">*</span></label>
          <input v-model="form.horaApertura" type="time" required />
        </div>

        <div class="campo">
          <label>Hora cierre <span class="req">*</span></label>
          <input v-model="form.horaCierre" type="time" required />
        </div>
      </div>

      <!-- Ubicación 3D -->
      <div class="fila-campos">
        <div class="campo">
          <label>Latitud (°) <span class="req">*</span></label>
          <input v-model.number="form.latitud" type="number" step="0.000001" min="-90" max="90" required />
        </div>

        <div class="campo">
          <label>Longitud (°) <span class="req">*</span></label>
          <input v-model.number="form.longitud" type="number" step="0.000001" min="-180" max="180" required />
        </div>

        <div class="campo">
          <label>Elevación (msnm) <span class="req">*</span></label>
          <input v-model.number="form.elevacion" type="number" step="0.01" min="0" required />
        </div>
      </div>

      <!-- Equipamiento (6 booleanos) -->
      <div class="caja-checks">
        <span class="etq">Equipamiento disponible en la parada</span>
        <div class="fila envolver checks">
          <label v-for="eq in EQUIPAMIENTO_PARADA" :key="eq.clave" class="interruptor">
            <input v-model="form[eq.clave]" type="checkbox" />
            <span class="pista" />{{ eq.etiqueta }}
          </label>
        </div>
      </div>

      <!-- En alta: tramos asociados (obligatorio RR-B-05 c) e hitos cercanos (opcional) -->
      <template v-if="!esEdicion">
        <div class="separador" />

        <div class="pila">
          <div class="fila entre envolver">
            <div>
              <h3>Tramos viales asociados (<code>asociada_a</code>) <span class="req">*</span></h3>
              <small class="tenue">Selecciona ≥ 1 tramo adyacente a esta parada (<code>RR-B-05 c</code>). Seleccionados: <b>{{ tramosSeleccionados.length }}</b>.</small>
            </div>
            <input v-model="busquedaTramo" class="entrada buscador-mini" placeholder="Filtrar tramos por vía, nodo o estado…" />
          </div>

          <div class="lista-tramos">
            <label v-for="t in tramosFiltrados" :key="claveTramo(t.codigovia, t.numerotramo)" class="item-tramo">
              <input v-model="tramosSeleccionados" type="checkbox" :value="claveTramo(t.codigovia, t.numerotramo)" />
              <span class="mono fuerte">{{ t.codigovia }} #{{ t.numerotramo }}</span>
              <span class="tenue peq">{{ t.nombrevia }}</span>
              <span class="mono mini tenue">{{ t.codigonodoinicio }}→{{ t.codigonodofin }}</span>
              <span class="chip derecha" :class="tonoEstadoTramo(t.estadooperativo)">{{ t.estadooperativo }}</span>
            </label>
            <p v-if="!tramosFiltrados.length" class="tenue peq vacio-mini">No hay tramos que coincidan con el filtro.</p>
          </div>
        </div>

        <div class="pila">
          <div>
            <h3>Hitos cercanos a pie (<code>cercana_a</code> · opcional)</h3>
            <small class="tenue">Puedes vincular hitos culturales cercanos ahora o después desde el botón «Vínculos».</small>
          </div>

          <div class="fila-hito">
            <div class="campo">
              <label>Hito turístico</label>
              <select v-model="hitoSel" @change="sugerirDistanciaHito">
                <option value="">Selecciona un hito…</option>
                <option v-for="h in hitosDisponibles" :key="claveHito(h)" :value="claveHito(h)">
                  {{ h.nombrehito }} — {{ h.nombremunicipio }}, {{ h.nombreestado }}
                </option>
              </select>
            </div>
            <div class="campo">
              <label>Distancia caminando (m)</label>
              <input v-model.number="distanciaHito" type="number" step="0.01" min="0" />
            </div>
            <button type="button" class="boton secundario" :disabled="!hitoSel" @click="agregarHitoCercano">
              <Icono nombre="mas" :tam="14" />Añadir
            </button>
          </div>

          <div v-if="hitosCercanos.length" class="fila envolver">
            <span v-for="hc in hitosCercanos" :key="hc.clave" class="chip azul">
              {{ hc.nombre }} ({{ numero(hc.distanciaCaminando, 0) }} m)
              <button type="button" class="chip-quitar" title="Quitar" @click="quitarHitoCercano(hc.clave)">
                <Icono nombre="x" :tam="12" />
              </button>
            </span>
          </div>
        </div>
      </template>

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
      <button type="button" class="boton" :disabled="guardando || !valido" @click="guardar">
        <Icono nombre="check" :tam="15" />{{ guardando ? 'Guardando…' : esEdicion ? 'Guardar cambios' : 'Registrar parada' }}
      </button>
    </template>
  </Modal>
</template>

<style scoped>
.caja-checks { display: flex; flex-direction: column; gap: 10px; padding: 12px; background: #f8f9fc; border: 1px solid var(--borde); border-radius: 10px; }
.checks { gap: 12px 20px; }
.buscador-mini { width: 280px; max-width: 100%; padding: 6px 10px; }
.lista-tramos { max-height: 190px; overflow-y: auto; border: 1px solid var(--borde); border-radius: 10px; padding: 6px; background: #fff; display: flex; flex-direction: column; gap: 4px; }
.item-tramo { display: flex; align-items: center; gap: 8px; padding: 6px 8px; border-radius: 7px; cursor: pointer; font-size: 12.5px; }
.item-tramo:hover { background: #f5f7fc; }
.item-tramo input { width: 15px; height: 15px; accent-color: var(--primario); flex-shrink: 0; }
.vacio-mini { padding: 12px; text-align: center; }
.fila-hito { display: grid; grid-template-columns: minmax(0, 1fr) 170px auto; gap: 10px; align-items: end; }
@media (max-width: 680px) { .fila-hito { grid-template-columns: 1fr; } }
.reglas-box { padding: 10px 12px; border: 1px solid var(--borde); border-radius: 10px; background: #fafbfe; }
.reglas { list-style: none; padding: 0; margin: 8px 0 0; display: grid; grid-template-columns: repeat(auto-fit, minmax(260px, 1fr)); gap: 6px 12px; font-size: 12px; color: var(--tenue); }
.reglas li { display: flex; align-items: center; gap: 7px; }
.ico-r { width: 16px; height: 16px; border-radius: 50%; display: grid; place-items: center; color: #fff; background: #dc2626; flex-shrink: 0; }
.reglas li.ok .ico-r { background: #16a34a; }
.reglas li.ok { color: var(--texto-2); }
.reglas b { color: var(--texto); }
</style>
