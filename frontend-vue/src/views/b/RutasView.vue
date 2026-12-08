<script setup lang="ts">
// Subfase 7A · Rutas, Consultas Complejas (CON-02, CON-03, CON-06), Accesibilidad (VA-B-03),
// Calculadora Dinámica (VA-B-02) y CRUD de Rutas Fijas (M-40), Dinámicas (M-41) y Etapas (REQ-B-05)
// Autoría: Aaron Rojas
import { computed, onMounted, reactive, ref, watch } from 'vue'
import { useRoute } from 'vue-router'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { avisar, ui } from '@/stores/ui'
import { numero } from '@/lib/formato'
import type { Columna } from '@/config/reportes'
import {
  distanciaTexto, duracionTexto,
  type CatalogosB, type Fila, type ParadaResumen, type RutaClave, type RutaResumen, type TramoRed,
} from '@/lib/moduloB'
import TablaDatos from '@/components/TablaDatos.vue'
import Kpi from '@/components/Kpi.vue'
import Modal from '@/components/Modal.vue'
import Icono from '@/components/Icono.vue'
import ConsultaCon02 from '@/components/b/ConsultaCon02.vue'
import ConsultaCon03 from '@/components/b/ConsultaCon03.vue'
import ConsultaCon06 from '@/components/b/ConsultaCon06.vue'
import ConsultaAccesibles from '@/components/b/ConsultaAccesibles.vue'
import CalculadoraRutaPanel from '@/components/b/CalculadoraRutaPanel.vue'
import RutaFormularioModal from '@/components/b/RutaFormularioModal.vue'
import RutaEtapasModal from '@/components/b/RutaEtapasModal.vue'

type TabId = 'catalogo' | 'calculadora' | 'con02' | 'con03' | 'con06' | 'accesibles'

const route = useRoute()
const tab = ref<TabId>('catalogo')

const esAdmin = computed(() => sesion.usuario?.tipoActor === 'admin')
const esVisitante = computed(() => sesion.usuario?.tipoActor === 'visitante')

const catalogos = ref<CatalogosB | null>(null)
const rutas = ref<RutaResumen[]>([])
const paradas = ref<ParadaResumen[]>([])
const tramos = ref<TramoRed[]>([])
const cargando = ref(false)
const error = ref('')

// Filtros del catálogo
const filtros = reactive({
  tipo: '',
  estado: '',
  municipio: '',
  dificultad: '',
  categoria: '',
  soloMias: false,
})

// Rutas preseleccionadas al saltar entre pestañas
const rutaCalc = ref<RutaClave | null>(null)
const rutaCon03 = ref<RutaClave | null>(null)
const rutaCon06 = ref<RutaClave | null>(null)
const calcRef = ref<InstanceType<typeof CalculadoraRutaPanel> | null>(null)

// Modales CRUD y etapas
const modalRuta = reactive<{ abierto: boolean; tipo: 'fija' | 'dinamica'; clave: RutaClave | null }>({
  abierto: false,
  tipo: 'fija',
  clave: null,
})
const modalEtapas = ref<RutaClave | null>(null)
const modalEliminar = ref<{ clave: RutaClave; tipo: 'fija' | 'dinamica' } | null>(null)
const eliminando = ref(false)

const municipiosFiltrados = computed(() => {
  const todos = catalogos.value?.municipios ?? []
  if (!filtros.estado) return todos
  return todos.filter((m) => m.nombreestado === filtros.estado)
})

watch(
  () => filtros.estado,
  () => {
    if (filtros.municipio && !municipiosFiltrados.value.some((m) => m.nombremunicipio === filtros.municipio)) {
      filtros.municipio = ''
    }
  },
)

const columnasCatalogo: Columna[] = [
  { clave: 'nombreestado', titulo: 'Estado' },
  { clave: 'nombremunicipio', titulo: 'Municipio' },
  { clave: 'nombreruta', titulo: 'Ruta' },
  { clave: 'tiporuta', titulo: 'Tipo' },
  { clave: 'niveldificultad', titulo: 'Dificultad' },
  { clave: 'mejorhorarioinicio', titulo: 'Inicio' },
  { clave: 'duracionestimada', titulo: 'Duración (min)', tipo: 'numero' },
  { clave: 'distanciatotalmetros', titulo: 'Distancia (m)', tipo: 'numero' },
  { clave: 'costobaseparadas', titulo: 'Costo base', tipo: 'dinero' },
  { clave: 'totaletapas', titulo: 'Etapas', tipo: 'numero' },
  { clave: 'categorias', titulo: 'Categorías' },
  { clave: 'curadorocreador', titulo: 'Curador / Creador' },
]

const filasVisibles = computed<Fila[]>(() => {
  const q = ui.busqueda.trim().toLowerCase()
  const lista = rutas.value as unknown as Fila[]
  if (!q) return lista
  return lista.filter((r) =>
    `${r.nombreestado ?? ''} ${r.nombremunicipio ?? ''} ${r.nombreruta ?? ''} ${r.categorias ?? ''} ${r.curadorocreador ?? ''} ${r.tiporuta ?? ''}`
      .toLowerCase()
      .includes(q),
  )
})

const kpisCatalogo = computed(() => {
  const total = rutas.value.length
  const fijas = rutas.value.filter((r) => r.tiporuta === 'fija').length
  const dinamicas = rutas.value.filter((r) => r.tiporuta === 'dinámica').length
  const durProm = total ? rutas.value.reduce((a, r) => a + Number(r.duracionestimada ?? 0), 0) / total : 0
  const distProm = total ? rutas.value.reduce((a, r) => a + Number(r.distanciatotalmetros ?? 0), 0) / total : 0
  return { total, fijas, dinamicas, durProm, distProm }
})

function puedeEditarRuta(r: Pick<RutaResumen, 'tiporuta'>): boolean {
  if (esAdmin.value && r.tiporuta === 'fija') return true
  if (esVisitante.value && r.tiporuta === 'dinámica') return true
  return false
}

function claveDeFila(f: Fila): RutaClave {
  return {
    estado: String(f.nombreestado ?? ''),
    municipio: String(f.nombremunicipio ?? ''),
    ruta: String(f.nombreruta ?? ''),
  }
}

async function cargarCatalogosYRed() {
  try {
    const [catRes, parRes, traRes] = await Promise.all([
      http.get('/b/catalogos'),
      http.get('/b/paradas'),
      http.get('/b/red-vial/tramos'),
    ])
    catalogos.value = catRes.data
    paradas.value = parRes.data
    tramos.value = traRes.data
  } catch (e) {
    avisar(mensajeError(e), 'error')
  }
}

async function cargarRutas() {
  cargando.value = true
  error.value = ''
  try {
    const params: Record<string, string | boolean> = {}
    if (filtros.tipo) params.tipo = filtros.tipo
    if (filtros.estado) params.estado = filtros.estado
    if (filtros.municipio) params.municipio = filtros.municipio
    if (filtros.dificultad) params.dificultad = filtros.dificultad
    if (filtros.categoria) params.categoria = filtros.categoria
    if (esVisitante.value && filtros.soloMias) params.soloMias = true

    rutas.value = (await http.get('/b/rutas', { params })).data
  } catch (e) {
    error.value = mensajeError(e)
    rutas.value = []
  } finally {
    cargando.value = false
  }
}

function limpiarFiltros() {
  filtros.tipo = ''
  filtros.estado = ''
  filtros.municipio = ''
  filtros.dificultad = ''
  filtros.categoria = ''
  filtros.soloMias = false
  cargarRutas()
}

function abrirCalculadora(clave: RutaClave) {
  rutaCalc.value = { ...clave }
  tab.value = 'calculadora'
}

function abrirServicios(clave: RutaClave) {
  rutaCon03.value = { ...clave }
  tab.value = 'con03'
}

function abrirParadas(clave: RutaClave) {
  rutaCon06.value = { ...clave }
  tab.value = 'con06'
}

function abrirCrear(tipo: 'fija' | 'dinamica') {
  modalRuta.tipo = tipo
  modalRuta.clave = null
  modalRuta.abierto = true
}

function abrirEditar(f: Fila) {
  modalRuta.tipo = f.tiporuta === 'dinámica' ? 'dinamica' : 'fija'
  modalRuta.clave = claveDeFila(f)
  modalRuta.abierto = true
}

function abrirEtapas(clave: RutaClave) {
  modalEtapas.value = { ...clave }
}

function solicitarEliminar(f: Fila) {
  modalEliminar.value = {
    clave: claveDeFila(f),
    tipo: f.tiporuta === 'dinámica' ? 'dinamica' : 'fija',
  }
}

async function confirmarEliminar() {
  if (!modalEliminar.value) return
  eliminando.value = true
  try {
    const endpoint = modalEliminar.value.tipo === 'fija' ? '/b/rutas/fijas' : '/b/rutas/dinamicas'
    const { data } = await http.delete(endpoint, { params: modalEliminar.value.clave })
    avisar(data?.mensaje ?? 'Ruta eliminada.')
    modalEliminar.value = null
    await cargarRutas()
  } catch (e) {
    avisar(mensajeError(e), 'error', 7000)
  } finally {
    eliminando.value = false
  }
}

async function trasGuardarRuta(clave: RutaClave) {
  modalRuta.abierto = false
  modalEtapas.value = null
  await cargarRutas()
  rutaCalc.value = { ...clave }
  if (tab.value === 'calculadora') calcRef.value?.calcular()
}

async function refrescarTodo() {
  await Promise.all([cargarCatalogosYRed(), cargarRutas()])
}

onMounted(async () => {
  const qTab = String(route.query.tab ?? '') as TabId
  if (['catalogo', 'calculadora', 'con02', 'con03', 'con06', 'accesibles'].includes(qTab)) {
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
    <button v-if="esAdmin" type="button" class="boton" @click="abrirCrear('fija')">
      <Icono nombre="mas" :tam="15" />Nueva ruta fija
    </button>
    <button v-if="esVisitante" type="button" class="boton oro" @click="abrirCrear('dinamica')">
      <Icono nombre="mas" :tam="15" />Nueva ruta dinámica
    </button>
  </Teleport>

  <div class="pila">
    <!-- Barra de navegación entre pantallas de la Subfase 7A -->
    <section class="tarjeta nav-tabs">
      <div class="segmento envolver-seg">
        <button type="button" :class="{ activo: tab === 'catalogo' }" @click="tab = 'catalogo'">
          <Icono nombre="ruta" :tam="14" />Catálogo y gestión
        </button>
        <button type="button" :class="{ activo: tab === 'calculadora' }" @click="tab = 'calculadora'">
          <Icono nombre="reloj" :tam="14" />Calculadora (M-42)
        </button>
        <button type="button" :class="{ activo: tab === 'con02' }" @click="tab = 'con02'">
          <Icono nombre="tag" :tam="14" />CON-02 · Categoría (M-10)
        </button>
        <button type="button" :class="{ activo: tab === 'con03' }" @click="tab = 'con03'">
          <Icono nombre="servicios" :tam="14" />CON-03 · Servicios (M-11)
        </button>
        <button type="button" :class="{ activo: tab === 'con06' }" @click="tab = 'con06'">
          <Icono nombre="bus" :tam="14" />CON-06 · Paradas/Vías (M-14)
        </button>
        <button type="button" :class="{ activo: tab === 'accesibles' }" @click="tab = 'accesibles'">
          <Icono nombre="accesible" :tam="14" />VA-B-03 · Accesibilidad (M-46)
        </button>
      </div>
    </section>

    <!-- ========================================================== TAB 1: CATÁLOGO Y CRUD -->
    <template v-if="tab === 'catalogo'">
      <section class="kpis">
        <Kpi icono="ruta" tono="azul" :valor="numero(kpisCatalogo.total)" etiqueta="Rutas disponibles" />
        <Kpi icono="escudo" tono="verde" :valor="numero(kpisCatalogo.fijas)" etiqueta="Rutas fijas (curadas)" />
        <Kpi icono="perfil" tono="morado" :valor="numero(kpisCatalogo.dinamicas)"
             :etiqueta="esVisitante ? 'Mis rutas dinámicas (RLS)' : 'Rutas dinámicas visibles'" />
        <Kpi icono="reloj" tono="naranja" :valor="duracionTexto(kpisCatalogo.durProm)"
             etiqueta="Duración promedio" :chip="distanciaTexto(kpisCatalogo.distProm)" chip-tono="azul" />
      </section>

      <section class="tarjeta">
        <div class="tarjeta-cab">
          <div>
            <h2>
              <Icono nombre="filtro" :tam="15" />
              {{ esAdmin ? 'Gestión de rutas fijas y catálogo general (REQ-B-03 · M-40)' : esVisitante ? 'Explorar rutas y gestionar mis rutas dinámicas (REQ-B-04 · M-41)' : 'Catálogo integral de rutas turísticas' }}
            </h2>
            <small>
              Lectura desde <code>v_ruta_resumen</code> (respeta RLS por rol).
              <span v-if="esAdmin"> Como administrador puedes crear, editar, reorganizar etapas y eliminar rutas fijas.</span>
              <span v-else-if="esVisitante"> Puedes crear y administrar tus propias rutas dinámicas y explorar todas las rutas fijas.</span>
            </small>
          </div>
          <label v-if="esVisitante" class="interruptor">
            <input v-model="filtros.soloMias" type="checkbox" @change="cargarRutas" />
            <span class="pista" />Solo mis rutas dinámicas
          </label>
        </div>

        <form class="filtros-cat" @submit.prevent="cargarRutas">
          <div class="campo">
            <label>Tipo de ruta</label>
            <select v-model="filtros.tipo" :disabled="filtros.soloMias">
              <option value="">Todas</option>
              <option value="fija">Fija</option>
              <option value="dinámica">Dinámica</option>
            </select>
          </div>

          <div class="campo">
            <label>Estado</label>
            <select v-model="filtros.estado">
              <option value="">Todos</option>
              <option v-for="e in catalogos?.estados ?? []" :key="e" :value="e">{{ e }}</option>
            </select>
          </div>

          <div class="campo">
            <label>Municipio</label>
            <select v-model="filtros.municipio">
              <option value="">Todos</option>
              <option v-for="m in municipiosFiltrados" :key="`${m.nombreestado}|${m.nombremunicipio}`" :value="m.nombremunicipio">
                {{ m.nombremunicipio }}
              </option>
            </select>
          </div>

          <div class="campo">
            <label>Dificultad</label>
            <select v-model="filtros.dificultad">
              <option value="">Todas</option>
              <option v-for="d in catalogos?.dificultadesRuta ?? ['baja', 'media', 'alta']" :key="d" :value="d">{{ d }}</option>
            </select>
          </div>

          <div class="campo">
            <label>Categoría</label>
            <select v-model="filtros.categoria">
              <option value="">Todas</option>
              <option v-for="c in catalogos?.categorias ?? []" :key="c.nombrecategoria" :value="c.nombrecategoria">
                {{ c.nombrecategoria }}
              </option>
            </select>
          </div>

          <div class="fila botones-f">
            <button type="submit" class="boton" :disabled="cargando">
              <Icono nombre="buscar" :tam="15" />Filtrar
            </button>
            <button type="button" class="boton secundario" :disabled="cargando" @click="limpiarFiltros">Limpiar</button>
          </div>
        </form>
      </section>

      <p v-if="error" class="aviso error" role="alert"><Icono nombre="incidencia" :tam="16" /><span>{{ error }}</span></p>

      <section class="tarjeta">
        <p v-if="cargando" class="cargando">Consultando catálogo de rutas…</p>
        <TablaDatos v-else :filas="filasVisibles" :columnas="columnasCatalogo" titulo="RutasVenezuela_catalogo_rutas">
          <template #acciones="{ fila }">
            <div class="fila acc-celda">
              <button type="button" class="boton secundario peq-btn" title="Calculadora dinámica (VA-B-02)"
                      @click="abrirCalculadora(claveDeFila(fila))">
                <Icono nombre="reloj" :tam="13" />Calcular
              </button>
              <button type="button" class="boton secundario peq-btn" title="Servicios en ruta (CON-03)"
                      @click="abrirServicios(claveDeFila(fila))">
                <Icono nombre="servicios" :tam="13" />
              </button>
              <button type="button" class="boton secundario peq-btn" title="Paradas y vías (CON-06)"
                      @click="abrirParadas(claveDeFila(fila))">
                <Icono nombre="bus" :tam="13" />
              </button>
              <template v-if="puedeEditarRuta({ tiporuta: String(fila.tiporuta ?? '') })">
                <button type="button" class="boton secundario peq-btn" title="Editar etapas y tramos (REQ-B-05)"
                        @click="abrirEtapas(claveDeFila(fila))">
                  <Icono nombre="ruta" :tam="13" />Etapas
                </button>
                <button type="button" class="boton secundario peq-btn" title="Editar ruta completa"
                        @click="abrirEditar(fila)">
                  <Icono nombre="editar" :tam="13" />
                </button>
                <button type="button" class="boton peligro peq-btn" title="Eliminar ruta"
                        @click="solicitarEliminar(fila)">
                  <Icono nombre="borrar" :tam="13" />
                </button>
              </template>
            </div>
          </template>
        </TablaDatos>
      </section>
    </template>

    <!-- ========================================================== TAB 2: CALCULADORA (VA-B-02) -->
    <CalculadoraRutaPanel
      v-else-if="tab === 'calculadora'"
      ref="calcRef"
      :rutas="rutas"
      :ruta-inicial="rutaCalc"
      :puede-editar="puedeEditarRuta"
      @abrir-servicios="abrirServicios"
      @abrir-paradas="abrirParadas"
      @editar-etapas="abrirEtapas"
    />

    <!-- ========================================================== TAB 3: CON-02 -->
    <ConsultaCon02
      v-else-if="tab === 'con02'"
      :catalogos="catalogos"
      @abrir-calculadora="abrirCalculadora"
      @abrir-servicios="abrirServicios"
      @abrir-paradas="abrirParadas"
    />

    <!-- ========================================================== TAB 4: CON-03 -->
    <ConsultaCon03
      v-else-if="tab === 'con03'"
      :rutas="rutas"
      :catalogos="catalogos"
      :ruta-inicial="rutaCon03"
    />

    <!-- ========================================================== TAB 5: CON-06 -->
    <ConsultaCon06
      v-else-if="tab === 'con06'"
      :rutas="rutas"
      :ruta-inicial="rutaCon06"
    />

    <!-- ========================================================== TAB 6: VA-B-03 -->
    <ConsultaAccesibles
      v-else-if="tab === 'accesibles'"
      :catalogos="catalogos"
      @abrir-calculadora="abrirCalculadora"
      @abrir-paradas="abrirParadas"
    />

    <!-- Modal Crear / Editar Ruta Fija (M-40) o Dinámica (M-41) -->
    <RutaFormularioModal
      v-if="modalRuta.abierto"
      :tipo="modalRuta.tipo"
      :clave-editar="modalRuta.clave"
      :catalogos="catalogos"
      :paradas="paradas"
      :tramos="tramos"
      @cerrar="modalRuta.abierto = false"
      @guardado="trasGuardarRuta"
    />

    <!-- Modal Editor Atómico de Etapas y Tramos (REQ-B-05) -->
    <RutaEtapasModal
      v-if="modalEtapas"
      :clave="modalEtapas"
      :catalogos="catalogos"
      :paradas="paradas"
      :tramos="tramos"
      @cerrar="modalEtapas = null"
      @guardado="trasGuardarRuta"
    />

    <!-- Modal Confirmar Eliminación -->
    <Modal
      v-if="modalEliminar"
      :ancho="460"
      titulo="Confirmar eliminación de ruta"
      :subtitulo="`${modalEliminar.clave.municipio}, ${modalEliminar.clave.estado}`"
      @cerrar="modalEliminar = null"
    >
      <p class="peq">
        ¿Deseas eliminar la ruta {{ modalEliminar.tipo === 'fija' ? 'fija' : 'dinámica' }}
        <b>«{{ modalEliminar.clave.ruta }}»</b>? Esta acción eliminará en cascada sus etapas, tramos transitados y categorías,
        y será rechazada por PostgreSQL si existen recorridos, evaluaciones o experiencias asociadas (<code>ON DELETE RESTRICT</code>).
      </p>
      <template #pie>
        <button type="button" class="boton secundario" :disabled="eliminando" @click="modalEliminar = null">Cancelar</button>
        <button type="button" class="boton peligro" :disabled="eliminando" @click="confirmarEliminar">
          <Icono nombre="borrar" :tam="14" />{{ eliminando ? 'Eliminando…' : 'Eliminar ruta' }}
        </button>
      </template>
    </Modal>
  </div>
</template>

<style scoped>
.nav-tabs { padding: 10px 12px; }
.envolver-seg { display: flex; flex-wrap: wrap; gap: 4px; width: 100%; }
.envolver-seg button { display: inline-flex; align-items: center; gap: 6px; padding: 7px 12px; }
.filtros-cat { display: grid; grid-template-columns: repeat(5, minmax(0, 1fr)) auto; gap: 10px; align-items: end; }
.botones-f { gap: 6px; }
.acc-celda { gap: 4px; flex-wrap: nowrap; }
.peq-btn { padding: 5px 8px; font-size: 11.5px; }
@media (max-width: 1180px) { .filtros-cat { grid-template-columns: repeat(3, minmax(0, 1fr)); } .botones-f { grid-column: 1 / -1; justify-content: flex-end; } }
@media (max-width: 680px) { .filtros-cat { grid-template-columns: 1fr; } }
</style>
