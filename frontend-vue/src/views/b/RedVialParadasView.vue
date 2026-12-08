<script setup lang="ts">
// Subfase 7B · Red Vial (M-38 · REQ-B-01) y Paradas de Transporte (M-39 · REQ-B-02)
// Lectura desde v_tramo_con_desnivel, via, nodo_vial y v_parada_estado; escritura exclusiva rol_admin.
// Autoría: Aaron Rojas
import { computed, onMounted, reactive, ref } from 'vue'
import { useRoute } from 'vue-router'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { avisar, ui } from '@/stores/ui'
import { hora, numero } from '@/lib/formato'
import type { Columna } from '@/config/reportes'
import {
  distanciaTexto, resumenEquipamiento,
  type CatalogosB, type Fila, type NodoVial, type ParadaResumen, type TramoRed, type ViaResumen,
} from '@/lib/moduloB'
import TablaDatos from '@/components/TablaDatos.vue'
import Kpi from '@/components/Kpi.vue'
import Modal from '@/components/Modal.vue'
import Icono from '@/components/Icono.vue'
import NodoFormularioModal from '@/components/b/NodoFormularioModal.vue'
import ViaFormularioModal from '@/components/b/ViaFormularioModal.vue'
import TramoFormularioModal from '@/components/b/TramoFormularioModal.vue'
import ParadaFormularioModal from '@/components/b/ParadaFormularioModal.vue'
import ParadaVinculosModal from '@/components/b/ParadaVinculosModal.vue'

type TabId = 'tramos' | 'vias' | 'nodos' | 'paradas'

const route = useRoute()
const tab = ref<TabId>('tramos')
const esAdmin = computed(() => sesion.usuario?.tipoActor === 'admin')

const catalogos = ref<CatalogosB | null>(null)
const nodos = ref<NodoVial[]>([])
const vias = ref<ViaResumen[]>([])
const viasTodas = ref<ViaResumen[]>([])
const tramos = ref<TramoRed[]>([])
const tramosTodos = ref<TramoRed[]>([])
const paradas = ref<ParadaResumen[]>([])

const cargando = ref(false)
const error = ref('')

// Filtros por pestaña
const filtrosTramos = reactive({
  codigoVia: '',
  estadoOperativo: '',
  trazado: '',
  modo: '',
})

const filtroTipoVia = ref('')

const filtrosParadas = reactive({
  modalidad: '',
  estadoOperativo: '',
  nivelAccesibilidad: '',
  disponibleTransbordo: '',
})

// Modales CRUD (M-38 / M-39)
const modalNodo = reactive<{ abierto: boolean; editar: NodoVial | null }>({ abierto: false, editar: null })
const modalVia = reactive<{ abierto: boolean; editar: ViaResumen | null }>({ abierto: false, editar: null })
const modalTramo = reactive<{ abierto: boolean; editar: TramoRed | null; codigoViaInicial: string }>({
  abierto: false,
  editar: null,
  codigoViaInicial: '',
})
const modalParada = reactive<{ abierto: boolean; editar: ParadaResumen | null }>({ abierto: false, editar: null })
const modalVinculos = reactive<{ abierto: boolean; codigoParada: string; seccion: 'tramos' | 'hitos' }>({
  abierto: false,
  codigoParada: '',
  seccion: 'tramos',
})

// Modal de detalle de tramos conectados a un nodo
const modalDetalleNodo = reactive<{
  abierto: boolean
  nodo: NodoVial | null
  tramos: TramoRed[]
  cargando: boolean
}>({ abierto: false, nodo: null, tramos: [], cargando: false })

// Modal de confirmación de eliminación
interface SolicitudEliminar {
  tipo: 'nodo' | 'via' | 'tramo' | 'parada'
  titulo: string
  subtitulo: string
  descripcion: string
  endpoint: string
}
const modalEliminar = ref<SolicitudEliminar | null>(null)
const eliminando = ref(false)

// ========================================================================= Columnas TablaDatos
const colsTramos: Columna[] = [
  { clave: 'codigovia', titulo: 'Código vía' },
  { clave: 'nombrevia', titulo: 'Vía' },
  { clave: 'tipovia', titulo: 'Tipo' },
  { clave: 'numerotramo', titulo: 'Tramo #', tipo: 'numero' },
  { clave: 'nodos', titulo: 'Nodos (Ini → Fin)' },
  { clave: 'longitud', titulo: 'Longitud (m)', tipo: 'numero' },
  { clave: 'desnivel', titulo: 'Desnivel (m)', tipo: 'numero' },
  { clave: 'pendienteporcentaje', titulo: 'Pendiente', tipo: 'porcentaje' },
  { clave: 'estadooperativo', titulo: 'Estado operativo' },
  { clave: 'trazado', titulo: 'Trazado' },
  { clave: 'condicionterreno', titulo: 'Terreno' },
  { clave: 'modospermitidos', titulo: 'Modos permitidos' },
  { clave: 'incidenciasactivas', titulo: 'Incidencias', tipo: 'numero' },
]

const colsVias: Columna[] = [
  { clave: 'codigovia', titulo: 'Código vía' },
  { clave: 'nombre', titulo: 'Nombre de la vía' },
  { clave: 'tipo', titulo: 'Tipo' },
  { clave: 'totaltramos', titulo: 'Tramos', tipo: 'numero' },
  { clave: 'longitudtotalmetros', titulo: 'Longitud total (m)', tipo: 'numero' },
  { clave: 'tramoshabilitados', titulo: 'Habilitados', tipo: 'numero' },
  { clave: 'tramoscierreparcial', titulo: 'Cierre parcial', tipo: 'numero' },
  { clave: 'tramoscierretotal', titulo: 'Cierre total', tipo: 'numero' },
]

const colsNodos: Columna[] = [
  { clave: 'codigonodo', titulo: 'Código nodo' },
  { clave: 'latitud', titulo: 'Latitud', tipo: 'numero' },
  { clave: 'longitud', titulo: 'Longitud', tipo: 'numero' },
  { clave: 'elevacion', titulo: 'Elevación (msnm)', tipo: 'numero' },
  { clave: 'tramosconectados', titulo: 'Tramos conectados', tipo: 'numero' },
]

const colsParadas: Columna[] = [
  { clave: 'codigoparada', titulo: 'Código' },
  { clave: 'nombre', titulo: 'Parada' },
  { clave: 'modalidad', titulo: 'Modalidad' },
  { clave: 'estadooperativo', titulo: 'Estado' },
  { clave: 'disponibletransbordo', titulo: 'Transbordo', tipo: 'logico' },
  { clave: 'nivelaccesibilidad', titulo: 'Accesibilidad' },
  { clave: 'tarifabasica', titulo: 'Tarifa', tipo: 'dinero' },
  { clave: 'horario', titulo: 'Horario' },
  { clave: 'frecuenciapromedio', titulo: 'Frec. (min)', tipo: 'numero' },
  { clave: 'aforomaximo', titulo: 'Aforo', tipo: 'numero' },
  { clave: 'equipamiento', titulo: 'Equipamiento' },
  { clave: 'totaltramosasociados', titulo: 'Tramos', tipo: 'numero' },
  { clave: 'tramoscierretotal', titulo: 'Cierres tot.', tipo: 'numero' },
  { clave: 'tramosconincidenciaactiva', titulo: 'Inc. vías', tipo: 'numero' },
]

// ========================================================================= Filas formateadas + filtro global
function coincideGlobal(texto: string): boolean {
  const q = ui.busqueda.trim().toLowerCase()
  return !q || texto.toLowerCase().includes(q)
}

const filasTramos = computed<Fila[]>(() =>
  tramos.value
    .map((t) => ({
      ...t,
      nodos: `${t.codigonodoinicio} → ${t.codigonodofin}`,
    }))
    .filter((f) =>
      coincideGlobal(
        `${f.codigovia} ${f.nombrevia} ${f.tipovia} ${f.numerotramo} ${f.nodos} ${f.estadooperativo} ${f.trazado} ${f.condicionterreno} ${f.modospermitidos ?? ''}`,
      ),
    ),
)

const filasVias = computed<Fila[]>(() =>
  vias.value
    .map((v) => ({ ...v }))
    .filter((f) => coincideGlobal(`${f.codigovia} ${f.nombre} ${f.tipo}`)),
)

const filasNodos = computed<Fila[]>(() =>
  nodos.value
    .map((n) => ({ ...n }))
    .filter((f) => coincideGlobal(`${f.codigonodo} ${f.latitud} ${f.longitud} ${f.elevacion}`)),
)

const filasParadas = computed<Fila[]>(() =>
  paradas.value
    .map((p) => ({
      ...p,
      horario: `${hora(p.horaapertura)}–${hora(p.horacierre)}`,
      equipamiento: resumenEquipamiento(p),
    }))
    .filter((f) =>
      coincideGlobal(
        `${f.codigoparada} ${f.nombre} ${f.modalidad} ${f.estadooperativo} ${f.nivelaccesibilidad} ${f.equipamiento}`,
      ),
    ),
)

// ========================================================================= KPIs por pestaña
const kpisTramos = computed(() => {
  const total = tramos.value.length
  const hab = tramos.value.filter((t) => t.estadooperativo === 'habilitado').length
  const parcial = tramos.value.filter((t) => t.estadooperativo === 'cierre parcial').length
  const totalCierre = tramos.value.filter((t) => t.estadooperativo === 'cierre total').length
  const conInc = tramos.value.filter((t) => Number(t.incidenciasactivas ?? 0) > 0).length
  const distTotal = tramos.value.reduce((a, t) => a + Number(t.longitud ?? 0), 0)
  return { total, hab, parcial, totalCierre, conInc, distTotal }
})

const kpisVias = computed(() => {
  const total = vias.value.length
  const tramosSum = vias.value.reduce((a, v) => a + Number(v.totaltramos ?? 0), 0)
  const longSum = vias.value.reduce((a, v) => a + Number(v.longitudtotalmetros ?? 0), 0)
  const conCierres = vias.value.filter(
    (v) => Number(v.tramoscierreparcial ?? 0) > 0 || Number(v.tramoscierretotal ?? 0) > 0,
  ).length
  return { total, tramosSum, longSum, conCierres }
})

const kpisNodos = computed(() => {
  const total = nodos.value.length
  const conectados = nodos.value.filter((n) => Number(n.tramosconectados ?? 0) > 0).length
  const elevs = nodos.value.map((n) => Number(n.elevacion ?? 0))
  const maxElev = elevs.length ? Math.max(...elevs) : 0
  const minElev = elevs.length ? Math.min(...elevs) : 0
  return { total, conectados, maxElev, minElev }
})

const kpisParadas = computed(() => {
  const total = paradas.value.length
  const transbordo = paradas.value.filter((p) => Boolean(p.disponibletransbordo)).length
  const restringidas = total - transbordo
  const conIncVial = paradas.value.filter((p) => Number(p.tramosconincidenciaactiva ?? 0) > 0).length
  return { total, transbordo, restringidas, conIncVial }
})

// ========================================================================= Cargas API
async function cargarCatalogosYBase() {
  const [catRes, nodRes, viaRes, traRes] = await Promise.all([
    http.get('/b/catalogos'),
    http.get('/b/red-vial/nodos'),
    http.get('/b/red-vial/vias'),
    http.get('/b/red-vial/tramos'),
  ])
  catalogos.value = catRes.data
  nodos.value = nodRes.data
  viasTodas.value = viaRes.data
  tramosTodos.value = traRes.data
}

async function cargarTramos() {
  const params: Record<string, string> = {}
  if (filtrosTramos.codigoVia) params.codigoVia = filtrosTramos.codigoVia
  if (filtrosTramos.estadoOperativo) params.estadoOperativo = filtrosTramos.estadoOperativo
  if (filtrosTramos.trazado) params.trazado = filtrosTramos.trazado
  if (filtrosTramos.modo) params.modo = filtrosTramos.modo
  tramos.value = (await http.get('/b/red-vial/tramos', { params })).data
}

async function cargarVias() {
  const params: Record<string, string> = {}
  if (filtroTipoVia.value) params.tipo = filtroTipoVia.value
  vias.value = (await http.get('/b/red-vial/vias', { params })).data
}

async function cargarParadas() {
  const params: Record<string, string | boolean> = {}
  if (filtrosParadas.modalidad) params.modalidad = filtrosParadas.modalidad
  if (filtrosParadas.estadoOperativo) params.estadoOperativo = filtrosParadas.estadoOperativo
  if (filtrosParadas.nivelAccesibilidad) params.nivelAccesibilidad = filtrosParadas.nivelAccesibilidad
  if (filtrosParadas.disponibleTransbordo === 'true') params.disponibleTransbordo = true
  if (filtrosParadas.disponibleTransbordo === 'false') params.disponibleTransbordo = false
  paradas.value = (await http.get('/b/paradas', { params })).data
}

async function refrescarTodo() {
  cargando.value = true
  error.value = ''
  try {
    await cargarCatalogosYBase()
    await Promise.all([cargarTramos(), cargarVias(), cargarParadas()])
  } catch (e) {
    error.value = mensajeError(e)
  } finally {
    cargando.value = false
  }
}

async function aplicarFiltrosTramos() {
  cargando.value = true
  error.value = ''
  try {
    await cargarTramos()
  } catch (e) {
    error.value = mensajeError(e)
  } finally {
    cargando.value = false
  }
}

function limpiarFiltrosTramos() {
  filtrosTramos.codigoVia = ''
  filtrosTramos.estadoOperativo = ''
  filtrosTramos.trazado = ''
  filtrosTramos.modo = ''
  aplicarFiltrosTramos()
}

async function aplicarFiltrosVias() {
  cargando.value = true
  error.value = ''
  try {
    await cargarVias()
  } catch (e) {
    error.value = mensajeError(e)
  } finally {
    cargando.value = false
  }
}

async function aplicarFiltrosParadas() {
  cargando.value = true
  error.value = ''
  try {
    await cargarParadas()
  } catch (e) {
    error.value = mensajeError(e)
  } finally {
    cargando.value = false
  }
}

function limpiarFiltrosParadas() {
  filtrosParadas.modalidad = ''
  filtrosParadas.estadoOperativo = ''
  filtrosParadas.nivelAccesibilidad = ''
  filtrosParadas.disponibleTransbordo = ''
  aplicarFiltrosParadas()
}

// ========================================================================= Acciones y modales
function verTramosDeVia(codigoVia: string) {
  filtrosTramos.codigoVia = codigoVia
  tab.value = 'tramos'
  aplicarFiltrosTramos()
}

async function verDetalleNodo(f: Fila) {
  const cod = String(f.codigonodo ?? '')
  modalDetalleNodo.nodo = f as unknown as NodoVial
  modalDetalleNodo.tramos = []
  modalDetalleNodo.abierto = true
  modalDetalleNodo.cargando = true
  try {
    const { data } = await http.get(`/b/red-vial/nodos/${encodeURIComponent(cod)}`)
    modalDetalleNodo.tramos = data?.tramos ?? []
  } catch (e) {
    avisar(mensajeError(e), 'error')
  } finally {
    modalDetalleNodo.cargando = false
  }
}

function abrirCrearNodo() {
  modalNodo.editar = null
  modalNodo.abierto = true
}

function abrirEditarNodo(f: Fila) {
  modalNodo.editar = f as unknown as NodoVial
  modalNodo.abierto = true
}

function abrirCrearVia() {
  modalVia.editar = null
  modalVia.abierto = true
}

function abrirEditarVia(f: Fila) {
  modalVia.editar = f as unknown as ViaResumen
  modalVia.abierto = true
}

function abrirCrearTramo(codigoViaInicial = '') {
  modalTramo.editar = null
  modalTramo.codigoViaInicial = codigoViaInicial
  modalTramo.abierto = true
}

function abrirEditarTramo(f: Fila) {
  modalTramo.editar = f as unknown as TramoRed
  modalTramo.codigoViaInicial = ''
  modalTramo.abierto = true
}

function abrirCrearParada() {
  modalParada.editar = null
  modalParada.abierto = true
}

function abrirEditarParada(f: Fila) {
  modalParada.editar = f as unknown as ParadaResumen
  modalParada.abierto = true
}

function abrirVinculosParada(f: Fila, seccion: 'tramos' | 'hitos' = 'tramos') {
  modalVinculos.codigoParada = String(f.codigoparada ?? '')
  modalVinculos.seccion = seccion
  modalVinculos.abierto = true
}

function solicitarEliminarNodo(f: Fila) {
  const cod = String(f.codigonodo ?? '')
  modalEliminar.value = {
    tipo: 'nodo',
    titulo: `Eliminar nodo vial ${cod}`,
    subtitulo: `Elevación ${numero(f.elevacion, 1)} msnm`,
    descripcion: `¿Deseas eliminar el nodo vial «${cod}»? PostgreSQL rechazará la operación si existen tramos conectados a este nodo (ON DELETE RESTRICT).`,
    endpoint: `/b/red-vial/nodos/${encodeURIComponent(cod)}`,
  }
}

function solicitarEliminarVia(f: Fila) {
  const cod = String(f.codigovia ?? '')
  modalEliminar.value = {
    tipo: 'via',
    titulo: `Eliminar vía ${cod}`,
    subtitulo: String(f.nombre ?? ''),
    descripcion: `¿Deseas eliminar la vía «${f.nombre}» (${cod}) y todos sus tramos en cascada? PostgreSQL bloqueará la eliminación si algún tramo es transitado por una ruta, tiene incidencias registradas o deja una parada sin tramos asociados (RR-B-05 c / ON DELETE RESTRICT).`,
    endpoint: `/b/red-vial/vias/${encodeURIComponent(cod)}`,
  }
}

function solicitarEliminarTramo(f: Fila) {
  const cod = String(f.codigovia ?? '')
  const num = Number(f.numerotramo ?? 0)
  modalEliminar.value = {
    tipo: 'tramo',
    titulo: `Eliminar tramo ${cod} #${num}`,
    subtitulo: `${f.nombrevia ?? ''} (${f.nodos ?? ''})`,
    descripcion: `¿Deseas eliminar el tramo ${cod} #${num}? PostgreSQL bloqueará la operación si es el único tramo de su vía (RR-B-05 a), si es transitado por rutas, si tiene incidencias o si deja alguna parada sin acceso transitable (RR-B-05 c / RR-B-14 a).`,
    endpoint: `/b/red-vial/tramos/${encodeURIComponent(cod)}/${num}`,
  }
}

function solicitarEliminarParada(f: Fila) {
  const cod = String(f.codigoparada ?? '')
  modalEliminar.value = {
    tipo: 'parada',
    titulo: `Eliminar parada ${cod}`,
    subtitulo: `${f.nombre ?? ''} (${f.modalidad ?? ''})`,
    descripcion: `¿Deseas eliminar la parada «${f.nombre}» (${cod})? Se eliminarán en cascada sus vínculos en asociada_a y cercana_a; PostgreSQL rechazará el borrado si la parada participa como etapa de alguna ruta (ON DELETE RESTRICT).`,
    endpoint: `/b/paradas/${encodeURIComponent(cod)}`,
  }
}

async function confirmarEliminar() {
  if (!modalEliminar.value) return
  eliminando.value = true
  try {
    const { data } = await http.delete(modalEliminar.value.endpoint)
    avisar(data?.mensaje ?? 'Registro eliminado correctamente.')
    modalEliminar.value = null
    await refrescarTodo()
  } catch (e) {
    avisar(mensajeError(e), 'error', 7000)
  } finally {
    eliminando.value = false
  }
}

async function trasGuardar() {
  modalNodo.abierto = false
  modalVia.abierto = false
  modalTramo.abierto = false
  modalParada.abierto = false
  await refrescarTodo()
}

onMounted(async () => {
  const qTab = String(route.query.tab ?? '') as TabId
  if (['tramos', 'vias', 'nodos', 'paradas'].includes(qTab)) {
    tab.value = qTab
  }
  await refrescarTodo()
})
</script>

<template>
  <Teleport defer to="#acciones-barra">
    <button type="button" class="boton secundario" :disabled="cargando" @click="refrescarTodo">
      <Icono nombre="refrescar" :tam="15" />Actualizar
    </button>
    <template v-if="esAdmin">
      <button v-if="tab === 'nodos'" type="button" class="boton" @click="abrirCrearNodo">
        <Icono nombre="mas" :tam="15" />Nuevo nodo
      </button>
      <button v-else-if="tab === 'vias'" type="button" class="boton" @click="abrirCrearVia">
        <Icono nombre="mas" :tam="15" />Nueva vía
      </button>
      <button v-else-if="tab === 'tramos'" type="button" class="boton" @click="abrirCrearTramo()">
        <Icono nombre="mas" :tam="15" />Nuevo tramo
      </button>
      <button v-else type="button" class="boton" @click="abrirCrearParada">
        <Icono nombre="mas" :tam="15" />Nueva parada
      </button>
    </template>
  </Teleport>

  <div class="pila">
    <!-- Aviso informativo para roles en modo solo lectura (ej. funcionario) -->
    <p v-if="!esAdmin" class="aviso info">
      <Icono nombre="info" :tam="16" />
      <span>
        <b>Modo consulta (REQ-B-01 / REQ-B-02):</b> tienes acceso de lectura a la red vial, desniveles, paradas, transbordos y sus vínculos
        <code>asociada_a</code> / <code>cercana_a</code>. La creación, edición y eliminación están reservadas al rol Administrador (<code>rol_admin</code>).
      </span>
    </p>

    <!-- Navegación entre las 4 secciones de Subfase 7B -->
    <section class="tarjeta nav-tabs">
      <div class="fila entre envolver">
        <div class="segmento envolver-seg">
          <button type="button" :class="{ activo: tab === 'tramos' }" @click="tab = 'tramos'">
            <Icono nombre="tramo" :tam="14" />Tramos · M-38 ({{ tramos.length }})
          </button>
          <button type="button" :class="{ activo: tab === 'vias' }" @click="tab = 'vias'">
            <Icono nombre="ruta" :tam="14" />Vías · M-38 ({{ vias.length }})
          </button>
          <button type="button" :class="{ activo: tab === 'nodos' }" @click="tab = 'nodos'">
            <Icono nombre="ubicacion" :tam="14" />Nodos viales · M-38 ({{ nodos.length }})
          </button>
          <button type="button" :class="{ activo: tab === 'paradas' }" @click="tab = 'paradas'">
            <Icono nombre="bus" :tam="14" />Paradas y transbordos · M-39 ({{ paradas.length }})
          </button>
        </div>

        <div v-if="esAdmin" class="fila envolver accesos-rapidos">
          <button type="button" class="boton secundario peq-btn" @click="abrirCrearNodo"><Icono nombre="mas" :tam="12" />Nodo</button>
          <button type="button" class="boton secundario peq-btn" @click="abrirCrearVia"><Icono nombre="mas" :tam="12" />Vía</button>
          <button type="button" class="boton secundario peq-btn" @click="abrirCrearTramo()"><Icono nombre="mas" :tam="12" />Tramo</button>
          <button type="button" class="boton secundario peq-btn" @click="abrirCrearParada"><Icono nombre="mas" :tam="12" />Parada</button>
        </div>
      </div>
    </section>

    <p v-if="error" class="aviso error" role="alert">
      <Icono nombre="incidencia" :tam="16" /><span>{{ error }}</span>
    </p>

    <!-- ========================================================== TAB 1: TRAMOS (v_tramo_con_desnivel) -->
    <template v-if="tab === 'tramos'">
      <section class="kpis">
        <Kpi icono="tramo" tono="azul" :valor="numero(kpisTramos.total)" etiqueta="Tramos listados"
             :chip="distanciaTexto(kpisTramos.distTotal)" chip-tono="azul" />
        <Kpi icono="check" tono="verde" :valor="numero(kpisTramos.hab)" etiqueta="Tramos habilitados" />
        <Kpi icono="incidencia" tono="naranja" :valor="numero(kpisTramos.parcial)" etiqueta="En cierre parcial" />
        <Kpi icono="x" tono="rojo" :valor="numero(kpisTramos.totalCierre)" etiqueta="En cierre total"
             :chip="`${kpisTramos.conInc} con inc.`" :chip-tono="kpisTramos.conInc > 0 ? 'rojo' : 'verde'" />
      </section>

      <section class="tarjeta">
        <div class="tarjeta-cab">
          <div>
            <h2><Icono nombre="filtro" :tam="15" />Tramos de la red vial con desnivel derivado (REQ-B-01 · RE-27 · M-38)</h2>
            <small>Lectura desde <code>v_tramo_con_desnivel</code>: <b>Desnivel</b> y <b>Pendiente</b> se derivan en tiempo real desde <code>nodo_vial</code> (D-10).</small>
          </div>
        </div>

        <form class="filtros-tramos" @submit.prevent="aplicarFiltrosTramos">
          <div class="campo">
            <label>Vía</label>
            <select v-model="filtrosTramos.codigoVia">
              <option value="">Todas las vías</option>
              <option v-for="v in viasTodas" :key="v.codigovia" :value="v.codigovia">
                {{ v.codigovia }} · {{ v.nombre }}
              </option>
            </select>
          </div>

          <div class="campo">
            <label>Estado operativo</label>
            <select v-model="filtrosTramos.estadoOperativo">
              <option value="">Todos</option>
              <option v-for="e in catalogos?.estadosTramo ?? ['habilitado', 'cierre parcial', 'cierre total']" :key="e" :value="e">
                {{ e }}
              </option>
            </select>
          </div>

          <div class="campo">
            <label>Trazado</label>
            <select v-model="filtrosTramos.trazado">
              <option value="">Todos</option>
              <option v-for="tr in catalogos?.trazadosTramo ?? ['a nivel', 'rampa', 'escalinata', 'elevado']" :key="tr" :value="tr">
                {{ tr }}
              </option>
            </select>
          </div>

          <div class="campo">
            <label>Modo permitido</label>
            <select v-model="filtrosTramos.modo">
              <option value="">Todos los modos</option>
              <option v-for="m in catalogos?.modosTransporte ?? []" :key="m" :value="m">{{ m }}</option>
            </select>
          </div>

          <div class="fila botones-f">
            <button type="submit" class="boton" :disabled="cargando"><Icono nombre="buscar" :tam="14" />Filtrar</button>
            <button type="button" class="boton secundario" :disabled="cargando" @click="limpiarFiltrosTramos">Limpiar</button>
          </div>
        </form>
      </section>

      <section class="tarjeta">
        <p v-if="cargando" class="cargando">Consultando tramos de la red vial…</p>
        <TablaDatos
          v-else
          :filas="filasTramos"
          :columnas="colsTramos"
          titulo="RutasVenezuela_red_vial_tramos"
          :resaltar="(f) => f.estadooperativo === 'cierre total' || Number(f.incidenciasactivas ?? 0) > 0"
        >
          <template v-if="esAdmin" #acciones="{ fila }">
            <div class="fila acc-celda">
              <button type="button" class="boton secundario peq-btn" title="Editar tramo y modos permitidos" @click="abrirEditarTramo(fila)">
                <Icono nombre="editar" :tam="13" />
              </button>
              <button type="button" class="boton peligro peq-btn" title="Eliminar tramo" @click="solicitarEliminarTramo(fila)">
                <Icono nombre="borrar" :tam="13" />
              </button>
            </div>
          </template>
        </TablaDatos>
      </section>
    </template>

    <!-- ========================================================== TAB 2: VÍAS (via) -->
    <template v-else-if="tab === 'vias'">
      <section class="kpis">
        <Kpi icono="ruta" tono="azul" :valor="numero(kpisVias.total)" etiqueta="Vías registradas" />
        <Kpi icono="tramo" tono="morado" :valor="numero(kpisVias.tramosSum)" etiqueta="Tramos acumulados" />
        <Kpi icono="ubicacion" tono="cielo" :valor="distanciaTexto(kpisVias.longSum)" etiqueta="Extensión vial total" />
        <Kpi icono="incidencia" :tono="kpisVias.conCierres > 0 ? 'naranja' : 'verde'" :valor="numero(kpisVias.conCierres)"
             etiqueta="Vías con cierres activos" />
      </section>

      <section class="tarjeta">
        <div class="tarjeta-cab">
          <div>
            <h2><Icono nombre="ruta" :tam="15" />Catálogo de vías urbanas y senderos (REQ-B-01 · M-38)</h2>
            <small>Toda vía debe conservar al menos 1 tramo (<code>RR-B-05 a</code>). Haz clic en «Tramos» para ver los segmentos de una vía.</small>
          </div>
          <form class="fila" @submit.prevent="aplicarFiltrosVias">
            <select v-model="filtroTipoVia" class="entrada sel-tipo" @change="aplicarFiltrosVias">
              <option value="">Todos los tipos de vía</option>
              <option v-for="t in catalogos?.tiposVia ?? []" :key="t" :value="t">{{ t }}</option>
            </select>
          </form>
        </div>

        <p v-if="cargando" class="cargando">Consultando vías…</p>
        <TablaDatos
          v-else
          :filas="filasVias"
          :columnas="colsVias"
          titulo="RutasVenezuela_red_vial_vias"
          :resaltar="(f) => Number(f.tramoscierretotal ?? 0) > 0"
        >
          <template #acciones="{ fila }">
            <div class="fila acc-celda">
              <button type="button" class="boton secundario peq-btn" title="Ver tramos de esta vía"
                      @click="verTramosDeVia(String(fila.codigovia))">
                <Icono nombre="tramo" :tam="13" />Tramos
              </button>
              <template v-if="esAdmin">
                <button type="button" class="boton secundario peq-btn" title="Añadir nuevo tramo a esta vía"
                        @click="abrirCrearTramo(String(fila.codigovia))">
                  <Icono nombre="mas" :tam="13" />Tramo
                </button>
                <button type="button" class="boton secundario peq-btn" title="Editar vía" @click="abrirEditarVia(fila)">
                  <Icono nombre="editar" :tam="13" />
                </button>
                <button type="button" class="boton peligro peq-btn" title="Eliminar vía" @click="solicitarEliminarVia(fila)">
                  <Icono nombre="borrar" :tam="13" />
                </button>
              </template>
            </div>
          </template>
        </TablaDatos>
      </section>
    </template>

    <!-- ========================================================== TAB 3: NODOS VIALES (nodo_vial) -->
    <template v-else-if="tab === 'nodos'">
      <section class="kpis">
        <Kpi icono="ubicacion" tono="azul" :valor="numero(kpisNodos.total)" etiqueta="Nodos viales 3D" />
        <Kpi icono="enlace" tono="verde" :valor="numero(kpisNodos.conectados)" etiqueta="Nodos conectados a tramos" />
        <Kpi icono="montana" tono="naranja" :valor="`${numero(kpisNodos.maxElev, 1)} m`" etiqueta="Elevación máxima" />
        <Kpi icono="hoja" tono="cielo" :valor="`${numero(kpisNodos.minElev, 1)} m`" etiqueta="Elevación mínima" />
      </section>

      <section class="tarjeta">
        <div class="tarjeta-cab">
          <div>
            <h2><Icono nombre="ubicacion" :tam="15" />Nodos viales tridimensionales (B-11 · D-04 · M-38)</h2>
            <small>Puntos explícitos de conexión entre tramos con Latitud, Longitud y Elevación (msnm) para validar continuidad (<code>RR-B-08</code>) y desnivel (<code>RE-27</code>).</small>
          </div>
        </div>

        <p v-if="cargando" class="cargando">Consultando nodos viales…</p>
        <TablaDatos v-else :filas="filasNodos" :columnas="colsNodos" titulo="RutasVenezuela_red_vial_nodos">
          <template #acciones="{ fila }">
            <div class="fila acc-celda">
              <button type="button" class="boton secundario peq-btn" title="Ver tramos conectados a este nodo" @click="verDetalleNodo(fila)">
                <Icono nombre="ojo" :tam="13" />Conexiones
              </button>
              <template v-if="esAdmin">
                <button type="button" class="boton secundario peq-btn" title="Editar nodo vial" @click="abrirEditarNodo(fila)">
                  <Icono nombre="editar" :tam="13" />
                </button>
                <button type="button" class="boton peligro peq-btn" title="Eliminar nodo vial" @click="solicitarEliminarNodo(fila)">
                  <Icono nombre="borrar" :tam="13" />
                </button>
              </template>
            </div>
          </template>
        </TablaDatos>
      </section>
    </template>

    <!-- ========================================================== TAB 4: PARADAS (v_parada_estado · M-39) -->
    <template v-else>
      <section class="kpis">
        <Kpi icono="bus" tono="azul" :valor="numero(kpisParadas.total)" etiqueta="Paradas registradas" />
        <Kpi icono="check" tono="verde" :valor="numero(kpisParadas.transbordo)" etiqueta="Disponibles para transbordo" />
        <Kpi icono="incidencia" :tono="kpisParadas.restringidas > 0 ? 'naranja' : 'verde'"
             :valor="numero(kpisParadas.restringidas)" etiqueta="Restringidas / sin transbordo" />
        <Kpi icono="tramo" :tono="kpisParadas.conIncVial > 0 ? 'rojo' : 'cielo'"
             :valor="numero(kpisParadas.conIncVial)" etiqueta="Con incidencia en vía adyacente" />
      </section>

      <section class="tarjeta">
        <div class="tarjeta-cab">
          <div>
            <h2><Icono nombre="bus" :tam="15" />Paradas de transporte y disponibilidad de transbordo (REQ-B-02 · RE-24 · M-39)</h2>
            <small>
              Lectura desde <code>v_parada_estado</code>: <b>DisponibleTransbordo</b> se deriva como <code>Sí</code> solo si la parada está activa y ningún tramo en <code>asociada_a</code> tiene «cierre total».
            </small>
          </div>
        </div>

        <form class="filtros-tramos" @submit.prevent="aplicarFiltrosParadas">
          <div class="campo">
            <label>Modalidad</label>
            <select v-model="filtrosParadas.modalidad">
              <option value="">Todas</option>
              <option v-for="m in catalogos?.modalidadesParada ?? []" :key="m" :value="m">{{ m }}</option>
            </select>
          </div>

          <div class="campo">
            <label>Estado operativo</label>
            <select v-model="filtrosParadas.estadoOperativo">
              <option value="">Todos</option>
              <option v-for="e in catalogos?.estadosParada ?? []" :key="e" :value="e">{{ e }}</option>
            </select>
          </div>

          <div class="campo">
            <label>Accesibilidad</label>
            <select v-model="filtrosParadas.nivelAccesibilidad">
              <option value="">Todas</option>
              <option v-for="a in catalogos?.nivelesAccesibilidad ?? []" :key="a" :value="a">{{ a }}</option>
            </select>
          </div>

          <div class="campo">
            <label>Disponible transbordo (RE-24)</label>
            <select v-model="filtrosParadas.disponibleTransbordo">
              <option value="">Todas</option>
              <option value="true">Sí (disponible)</option>
              <option value="false">No (restringida)</option>
            </select>
          </div>

          <div class="fila botones-f">
            <button type="submit" class="boton" :disabled="cargando"><Icono nombre="buscar" :tam="14" />Filtrar</button>
            <button type="button" class="boton secundario" :disabled="cargando" @click="limpiarFiltrosParadas">Limpiar</button>
          </div>
        </form>
      </section>

      <section class="tarjeta">
        <p v-if="cargando" class="cargando">Consultando paradas de transporte…</p>
        <TablaDatos
          v-else
          :filas="filasParadas"
          :columnas="colsParadas"
          titulo="RutasVenezuela_paradas_transporte"
          :resaltar="(f) => !f.disponibletransbordo || f.estadooperativo !== 'activa' || Number(f.tramosconincidenciaactiva ?? 0) > 0"
        >
          <template #acciones="{ fila }">
            <div class="fila acc-celda">
              <button
                type="button"
                class="boton secundario peq-btn"
                :title="esAdmin ? 'Gestionar tramos asociados (asociada_a)' : 'Ver tramos asociados (asociada_a)'"
                @click="abrirVinculosParada(fila, 'tramos')"
              >
                <Icono nombre="tramo" :tam="13" />Tramos
              </button>
              <button
                type="button"
                class="boton secundario peq-btn"
                :title="esAdmin ? 'Gestionar hitos cercanos (cercana_a)' : 'Ver hitos cercanos (cercana_a)'"
                @click="abrirVinculosParada(fila, 'hitos')"
              >
                <Icono nombre="hito" :tam="13" />Hitos
              </button>
              <template v-if="esAdmin">
                <button type="button" class="boton secundario peq-btn" title="Editar parada" @click="abrirEditarParada(fila)">
                  <Icono nombre="editar" :tam="13" />
                </button>
                <button type="button" class="boton peligro peq-btn" title="Eliminar parada" @click="solicitarEliminarParada(fila)">
                  <Icono nombre="borrar" :tam="13" />
                </button>
              </template>
            </div>
          </template>
        </TablaDatos>
      </section>
    </template>

    <!-- ========================================================== MODALES -->
    <NodoFormularioModal
      v-if="modalNodo.abierto"
      :nodo-editar="modalNodo.editar"
      @cerrar="modalNodo.abierto = false"
      @guardado="trasGuardar"
    />

    <ViaFormularioModal
      v-if="modalVia.abierto"
      :via-editar="modalVia.editar"
      :catalogos="catalogos"
      :nodos="nodos"
      @cerrar="modalVia.abierto = false"
      @guardado="trasGuardar"
    />

    <TramoFormularioModal
      v-if="modalTramo.abierto"
      :tramo-editar="modalTramo.editar"
      :codigo-via-inicial="modalTramo.codigoViaInicial"
      :catalogos="catalogos"
      :vias="viasTodas"
      :nodos="nodos"
      @cerrar="modalTramo.abierto = false"
      @guardado="trasGuardar"
    />

    <ParadaFormularioModal
      v-if="modalParada.abierto"
      :parada-editar="modalParada.editar"
      :catalogos="catalogos"
      :tramos="tramosTodos"
      @cerrar="modalParada.abierto = false"
      @guardado="trasGuardar"
    />

    <ParadaVinculosModal
      v-if="modalVinculos.abierto"
      :codigo-parada="modalVinculos.codigoParada"
      :solo-lectura="!esAdmin"
      :seccion-inicial="modalVinculos.seccion"
      :catalogos="catalogos"
      :tramos="tramosTodos"
      @cerrar="modalVinculos.abierto = false"
      @actualizado="refrescarTodo"
    />

    <!-- Modal Detalle de Conexiones de Nodo Vial -->
    <Modal
      v-if="modalDetalleNodo.abierto && modalDetalleNodo.nodo"
      :ancho="860"
      :titulo="`Conexiones del nodo vial ${modalDetalleNodo.nodo.codigonodo}`"
      :subtitulo="`Lat: ${numero(modalDetalleNodo.nodo.latitud, 6)} · Lon: ${numero(modalDetalleNodo.nodo.longitud, 6)} · Elevación: ${numero(modalDetalleNodo.nodo.elevacion, 2)} msnm`"
      @cerrar="modalDetalleNodo.abierto = false"
    >
      <p v-if="modalDetalleNodo.cargando" class="cargando">Consultando tramos conectados…</p>
      <TablaDatos
        v-else
        :filas="modalDetalleNodo.tramos.map((t) => ({ ...t, nodos: `${t.codigonodoinicio} → ${t.codigonodofin}` }))"
        :columnas="colsTramos"
        :por-pagina="10"
        :titulo="`Nodo_${modalDetalleNodo.nodo.codigonodo}_tramos`"
      />
      <template #pie>
        <button type="button" class="boton secundario" @click="modalDetalleNodo.abierto = false">Cerrar</button>
      </template>
    </Modal>

    <!-- Modal Confirmar Eliminación -->
    <Modal
      v-if="modalEliminar"
      :ancho="480"
      :titulo="modalEliminar.titulo"
      :subtitulo="modalEliminar.subtitulo"
      @cerrar="modalEliminar = null"
    >
      <p class="peq">{{ modalEliminar.descripcion }}</p>
      <template #pie>
        <button type="button" class="boton secundario" :disabled="eliminando" @click="modalEliminar = null">Cancelar</button>
        <button type="button" class="boton peligro" :disabled="eliminando" @click="confirmarEliminar">
          <Icono nombre="borrar" :tam="14" />{{ eliminando ? 'Eliminando…' : 'Confirmar eliminación' }}
        </button>
      </template>
    </Modal>
  </div>
</template>

<style scoped>
.nav-tabs { padding: 10px 12px; }
.envolver-seg { display: flex; flex-wrap: wrap; gap: 4px; }
.envolver-seg button { display: inline-flex; align-items: center; gap: 6px; padding: 7px 12px; }
.accesos-rapidos { gap: 6px; }
.filtros-tramos { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)) auto; gap: 10px; align-items: end; }
.sel-tipo { width: 220px; }
.botones-f { gap: 6px; }
.acc-celda { gap: 4px; flex-wrap: nowrap; }
.peq-btn { padding: 5px 8px; font-size: 11.5px; }
@media (max-width: 1120px) { .filtros-tramos { grid-template-columns: repeat(2, minmax(0, 1fr)); } .botones-f { grid-column: 1 / -1; justify-content: flex-end; } }
@media (max-width: 680px) { .filtros-tramos { grid-template-columns: 1fr; } }
</style>
