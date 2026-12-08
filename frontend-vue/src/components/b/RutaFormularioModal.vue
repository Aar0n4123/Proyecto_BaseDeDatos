<script setup lang="ts">
// M-40 (REQ-B-03 Rutas fijas · admin) y M-41 (REQ-B-04 Rutas dinámicas · visitante) · Autoría: Aaron Rojas
import { computed, onMounted, reactive, ref, watch } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { hora } from '@/lib/formato'
import {
  claveHito, claveTramo, indicesContinuidadRota, parseClaveHito, tieneTramosDuplicados,
  type CatalogosB, type EtapaForm, type ParadaResumen, type RutaClave, type TramoRed,
} from '@/lib/moduloB'
import Modal from '@/components/Modal.vue'
import Icono from '@/components/Icono.vue'
import EditorEtapasTramos from './EditorEtapasTramos.vue'

const props = defineProps<{
  tipo: 'fija' | 'dinamica'
  claveEditar?: RutaClave | null
  catalogos: CatalogosB | null
  paradas: ParadaResumen[]
  tramos: TramoRed[]
}>()

const emit = defineEmits<{
  cerrar: []
  guardado: [clave: RutaClave]
}>()

const esEdicion = computed(() => !!props.claveEditar)
const cargando = ref(false)
const guardando = ref(false)
const errorForm = ref('')
let seqUid = 1

const form = reactive({
  nombreEstado: '',
  nombreMunicipio: '',
  nombreRuta: '',
  mejorHorarioInicio: '08:30',
  nivelDificultad: 'media',
  expertoCurador: '',
  categorias: [] as string[],
  preferenciasTransporte: ['a pie'] as string[],
  etapas: [] as EtapaForm[],
})

const municipiosFiltrados = computed(() => {
  const todos = props.catalogos?.municipios ?? []
  if (!form.nombreEstado) return []
  return todos.filter((m) => m.nombreestado === form.nombreEstado)
})

const mapaTramos = computed(() => {
  const m = new Map<string, TramoRed>()
  for (const t of props.tramos) m.set(claveTramo(t.codigovia, t.numerotramo), t)
  return m
})

watch(
  () => form.nombreEstado,
  () => {
    if (esEdicion.value) return
    const validos = municipiosFiltrados.value
    if (!validos.some((m) => m.nombremunicipio === form.nombreMunicipio)) {
      form.nombreMunicipio = validos[0]?.nombremunicipio ?? ''
    }
  },
)

const reglas = computed(() => {
  const lista: { cod: string; texto: string; ok: boolean }[] = [
    { cod: 'RR-B-04a', texto: 'Al menos 1 categoría asignada', ok: form.categorias.length >= 1 },
    { cod: 'RR-B-04b', texto: 'Al menos 2 etapas definidas', ok: form.etapas.length >= 2 },
    {
      cod: 'RR-B-01',
      texto: 'Cada etapa apunta a un hito o a una parada',
      ok:
        form.etapas.length > 0 &&
        form.etapas.every((e) => (e.tipoPunto === 'hito' ? !!e.hitoClave : !!e.codigoParada)),
    },
    {
      cod: 'RR-B-07',
      texto: 'Etapa 1 con TiempoTraslado = 0 y orden correlativo',
      ok: !form.etapas.length || Number(form.etapas[0]!.tiempoTraslado) === 0,
    },
    {
      cod: 'RR-B-09',
      texto: 'Si etapa 1 es hito, coincide con estado/municipio de la ruta',
      ok: (() => {
        const e1 = form.etapas[0]
        if (!e1 || e1.tipoPunto !== 'hito' || !e1.hitoClave) return true
        const h = parseClaveHito(e1.hitoClave)
        return !!h && h.estado === form.nombreEstado && h.municipio === form.nombreMunicipio
      })(),
    },
    {
      cod: 'RR-B-08',
      texto: 'Continuidad nodal sin duplicados en tramos de cada etapa',
      ok: form.etapas.every(
        (e) =>
          indicesContinuidadRota(e.tramos, mapaTramos.value).length === 0 &&
          !tieneTramosDuplicados(e.tramos),
      ),
    },
  ]
  if (props.tipo === 'dinamica') {
    lista.splice(1, 0, {
      cod: 'RR-B-05d',
      texto: 'Al menos 1 preferencia de transporte',
      ok: form.preferenciasTransporte.length >= 1,
    })
  }
  return lista
})

const camposBaseListos = computed(
  () =>
    !!form.nombreEstado &&
    !!form.nombreMunicipio &&
    !!form.nombreRuta.trim() &&
    !!form.mejorHorarioInicio &&
    !!form.nivelDificultad &&
    (props.tipo === 'dinamica' || !!form.expertoCurador.trim()),
)

async function inicializar() {
  if (props.claveEditar) {
    cargando.value = true
    try {
      const { data } = await http.get('/b/rutas/detalle', { params: props.claveEditar })
      const r = data.resumen ?? {}
      form.nombreEstado = String(r.nombreestado ?? props.claveEditar.estado)
      form.nombreMunicipio = String(r.nombremunicipio ?? props.claveEditar.municipio)
      form.nombreRuta = String(r.nombreruta ?? props.claveEditar.ruta)
      form.mejorHorarioInicio = hora(r.mejorhorarioinicio) !== '—' ? hora(r.mejorhorarioinicio) : '08:30'
      form.nivelDificultad = String(r.niveldificultad ?? 'media')
      form.expertoCurador = String(r.expertocurador ?? '')
      form.categorias = [...(data.categorias ?? [])]
      form.preferenciasTransporte = [...(data.preferenciasTransporte ?? [])]
      form.etapas = (data.etapas ?? []).map((e: Record<string, unknown>, idx: number) => ({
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
  } else {
    const primerEstado = props.catalogos?.estados[0] ?? ''
    form.nombreEstado = primerEstado
    const muns = (props.catalogos?.municipios ?? []).filter((m) => m.nombreestado === primerEstado)
    form.nombreMunicipio = muns[0]?.nombremunicipio ?? ''
    if (props.catalogos?.categorias[0]) {
      form.categorias = [props.catalogos.categorias[0].nombrecategoria]
    }
    const hitosLocales = (props.catalogos?.hitos ?? []).filter(
      (h) => h.nombreestado === form.nombreEstado && h.nombremunicipio === form.nombreMunicipio,
    )
    form.etapas = [
      {
        uid: ++seqUid,
        tipoPunto: 'hito',
        hitoClave: hitosLocales[0] ? claveHito(hitosLocales[0]) : '',
        codigoParada: '',
        tiempoTraslado: 0,
        tiempoPermanencia: 30,
        tramos: [],
      },
      {
        uid: ++seqUid,
        tipoPunto: 'hito',
        hitoClave: hitosLocales[1] ? claveHito(hitosLocales[1]) : hitosLocales[0] ? claveHito(hitosLocales[0]) : '',
        codigoParada: '',
        tiempoTraslado: 15,
        tiempoPermanencia: 30,
        tramos: [],
      },
    ]
  }
}

function construirEtapasPayload() {
  return form.etapas.map((e, i) => ({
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
}

async function guardar() {
  errorForm.value = ''
  guardando.value = true
  try {
    const endpoint = props.tipo === 'fija' ? '/b/rutas/fijas' : '/b/rutas/dinamicas'
    const base = {
      nombreEstado: form.nombreEstado,
      nombreMunicipio: form.nombreMunicipio,
      nombreRuta: form.nombreRuta.trim(),
      mejorHorarioInicio: form.mejorHorarioInicio,
      nivelDificultad: form.nivelDificultad,
      categorias: form.categorias,
      etapas: construirEtapasPayload(),
    }
    const payload =
      props.tipo === 'fija'
        ? { ...base, expertoCurador: form.expertoCurador.trim() }
        : { ...base, preferenciasTransporte: form.preferenciasTransporte }

    const resp = esEdicion.value
      ? await http.put(endpoint, payload, { params: props.claveEditar! })
      : await http.post(endpoint, payload)

    avisar(resp.data?.mensaje ?? 'Ruta guardada correctamente.')
    emit('guardado', {
      estado: form.nombreEstado,
      municipio: form.nombreMunicipio,
      ruta: form.nombreRuta.trim(),
    })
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
    :ancho="960"
    :titulo="`${esEdicion ? 'Editar' : 'Nueva'} ruta ${tipo === 'fija' ? 'fija (REQ-B-03 · M-40)' : 'dinámica (REQ-B-04 · M-41)'}`"
    :subtitulo="tipo === 'fija' ? 'Curada por experto · exclusiva del administrador' : 'Personalizada por ti · protegida por RLS de visitante'"
    @cerrar="emit('cerrar')"
  >
    <p v-if="cargando" class="cargando">Cargando datos de la ruta…</p>
    <div v-else class="pila">
      <p v-if="errorForm" class="aviso error" role="alert">
        <Icono nombre="incidencia" :tam="16" /><span>{{ errorForm }}</span>
      </p>

      <!-- Datos generales -->
      <div class="fila-campos">
        <div class="campo">
          <label>Estado origen <span class="req">*</span></label>
          <select v-model="form.nombreEstado" :disabled="esEdicion" required>
            <option value="" disabled>Selecciona estado…</option>
            <option v-for="e in catalogos?.estados ?? []" :key="e" :value="e">{{ e }}</option>
          </select>
        </div>

        <div class="campo">
          <label>Municipio origen <span class="req">*</span></label>
          <select v-model="form.nombreMunicipio" :disabled="esEdicion || !form.nombreEstado" required>
            <option value="" disabled>Selecciona municipio…</option>
            <option v-for="m in municipiosFiltrados" :key="m.nombremunicipio" :value="m.nombremunicipio">
              {{ m.nombremunicipio }}
            </option>
          </select>
        </div>

        <div class="campo">
          <label>Mejor horario de inicio <span class="req">*</span></label>
          <input v-model="form.mejorHorarioInicio" type="time" required />
        </div>

        <div class="campo">
          <label>Nivel de dificultad <span class="req">*</span></label>
          <select v-model="form.nivelDificultad" required>
            <option v-for="d in catalogos?.dificultadesRuta ?? ['baja', 'media', 'alta']" :key="d" :value="d">{{ d }}</option>
          </select>
        </div>
      </div>

      <div class="fila-campos">
        <div class="campo">
          <label>Nombre de la ruta <span class="req">*</span></label>
          <input v-model="form.nombreRuta" maxlength="100" placeholder="Ej. Circuito Patrimonial del Centro Histórico" required />
        </div>

        <div v-if="tipo === 'fija'" class="campo">
          <label>Experto curador <span class="req">*</span></label>
          <input v-model="form.expertoCurador" maxlength="100" placeholder="Ej. Dra. Elena Zambrano" required />
        </div>
      </div>

      <!-- Categorías y preferencias -->
      <div class="caja-checks">
        <div class="grupo">
          <span class="etq">Categorías temáticas <span class="req">*</span> (mín. 1 · RR-B-04)</span>
          <div class="fila envolver checks">
            <label v-for="c in catalogos?.categorias ?? []" :key="c.nombrecategoria" class="casilla">
              <input v-model="form.categorias" type="checkbox" :value="c.nombrecategoria" />
              {{ c.nombrecategoria }}
            </label>
          </div>
        </div>

        <div v-if="tipo === 'dinamica'" class="grupo">
          <span class="etq">Preferencias de transporte <span class="req">*</span> (mín. 1 · RR-B-05 d)</span>
          <div class="fila envolver checks">
            <label v-for="m in catalogos?.modosTransporte ?? []" :key="m" class="casilla">
              <input v-model="form.preferenciasTransporte" type="checkbox" :value="m" />
              {{ m }}
            </label>
          </div>
        </div>
      </div>

      <!-- Editor de Etapas + TRANSITA -->
      <EditorEtapasTramos
        v-model="form.etapas"
        :estado-ruta="form.nombreEstado"
        :municipio-ruta="form.nombreMunicipio"
        :hitos="catalogos?.hitos ?? []"
        :paradas="paradas"
        :tramos="tramos"
      />

      <!-- Lista de verificación de reglas -->
      <section class="reglas-box">
        <span class="etq">Verificación previa de reglas del modelo (también validadas en transacción PostgreSQL)</span>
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
      <button type="button" class="boton" :disabled="guardando || cargando || !camposBaseListos" @click="guardar">
        <Icono nombre="check" :tam="15" />{{ guardando ? 'Guardando…' : esEdicion ? 'Guardar cambios' : 'Crear ruta' }}
      </button>
    </template>
  </Modal>
</template>

<style scoped>
.caja-checks { display: flex; flex-direction: column; gap: 12px; padding: 12px; background: #f8f9fc; border: 1px solid var(--borde); border-radius: 10px; }
.grupo { display: flex; flex-direction: column; gap: 7px; }
.checks { gap: 12px 16px; }
.reglas-box { padding: 10px 12px; border: 1px solid var(--borde); border-radius: 10px; background: #fafbfe; }
.reglas { list-style: none; padding: 0; margin: 8px 0 0; display: grid; grid-template-columns: repeat(auto-fit, minmax(260px, 1fr)); gap: 6px 12px; font-size: 12px; color: var(--tenue); }
.reglas li { display: flex; align-items: center; gap: 7px; }
.ico-r { width: 16px; height: 16px; border-radius: 50%; display: grid; place-items: center; color: #fff; background: #dc2626; flex-shrink: 0; }
.reglas li.ok .ico-r { background: #16a34a; }
.reglas li.ok { color: var(--texto-2); }
.reglas b { color: var(--texto); }
</style>
