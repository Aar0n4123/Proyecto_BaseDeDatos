<script setup lang="ts">
// Subfase 7C · Incidencias y Prórrogas (M-43 / M-44 · REQ-B-06, REQ-B-07, REQ-B-08)
// Reporte (visitante, guía, funcionario), validación/descarte/prórroga/cierre (funcionario) y seguimiento (admin/institución/comercio).
// Sin eliminación física (REQ-B-06 / REQ-B-08). Autoría: Aaron Rojas
import { computed, onMounted, reactive, ref } from 'vue'
import { useRoute } from 'vue-router'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { avisar, notificarCambioNotifs, ui } from '@/stores/ui'
import { fechaHora, numero } from '@/lib/formato'
import type { Columna } from '@/config/reportes'
import {
  codigoIncidencia, estadoVencimiento, etiquetaEstatusIncidencia, etiquetaSeveridad,
  etiquetaTipoActorCorto,
  type CatalogosB, type Fila, type IncidenciaDetalle, type IncidenciaResumen, type TramoRed, type ViaResumen,
} from '@/lib/moduloB'
import TablaDatos from '@/components/TablaDatos.vue'
import Kpi from '@/components/Kpi.vue'
import Modal from '@/components/Modal.vue'
import Icono from '@/components/Icono.vue'
import IncidenciaReporteModal from '@/components/b/IncidenciaReporteModal.vue'
import IncidenciaDetalleModal from '@/components/b/IncidenciaDetalleModal.vue'
import IncidenciaConfirmarModal from '@/components/b/IncidenciaConfirmarModal.vue'
import IncidenciaProrrogaModal from '@/components/b/IncidenciaProrrogaModal.vue'

type TabEstatus = '' | 'preliminar' | 'activo' | 'resuelto'

const route = useRoute()
const rol = computed(() => sesion.usuario?.tipoActor ?? 'visitante')
const puedeReportar = computed(() => ['visitante', 'guia', 'funcionario'].includes(rol.value))
const esFuncionario = computed(() => rol.value === 'funcionario')
const tieneAccesoGestion = computed(() => ['admin', 'institucion', 'funcionario'].includes(rol.value))

const catalogos = ref<CatalogosB | null>(null)
const vias = ref<ViaResumen[]>([])
const tramos = ref<TramoRed[]>([])
const incidencias = ref<IncidenciaResumen[]>([])

const cargando = ref(false)
const error = ref('')

// Filtros contra GET /api/b/incidencias
const filtros = reactive({
  estatus: '' as TabEstatus,
  severidad: '',
  tipoObjeto: '',
  codigoVia: '',
  estadoHito: '',
  soloMias: false,
})

// Modales
const modalReportar = ref(false)
const modalDetalleId = ref<number | null>(null)
const modalConfirmar = ref<IncidenciaResumen | null>(null)
const modalProrroga = ref<IncidenciaResumen | null>(null)

interface SolicitudAccion {
  tipo: 'descartar' | 'cerrar'
  incidencia: IncidenciaResumen
  titulo: string
  subtitulo: string
  descripcion: string
  textoBoton: string
  claseBoton: string
}
const modalAccion = ref<SolicitudAccion | null>(null)
const ejecutandoAccion = ref(false)

// ========================================================================= Columnas TablaDatos
const columnas = computed<Columna[]>(() => {
  const base: Columna[] = [
    { clave: 'codigo', titulo: 'Código' },
    { clave: 'objetoafectado', titulo: 'Objeto afectado' },
    { clave: 'tipoetiqueta', titulo: 'Tipo' },
    { clave: 'severidadetiqueta', titulo: 'Severidad' },
    { clave: 'estatusetiqueta', titulo: 'Estatus' },
    { clave: 'fechahoradeteccion', titulo: 'Detección', tipo: 'fechahora' },
    { clave: 'fechaestimadaresolucion', titulo: 'Est. original', tipo: 'fechahora' },
    { clave: 'fecharesolucionvigente', titulo: 'Resolución vigente', tipo: 'fechahora' },
    { clave: 'vencimiento', titulo: 'Plazo' },
    { clave: 'cantidadprorrogas', titulo: 'Prórrogas', tipo: 'numero' },
    { clave: 'reportante', titulo: 'Reportado por' },
  ]
  if (tieneAccesoGestion.value) {
    base.push(
      { clave: 'gestor', titulo: 'Gestor' },
      { clave: 'fechahoravalidacion', titulo: 'Validación', tipo: 'fechahora' },
      { clave: 'fechahoracierre', titulo: 'Cierre', tipo: 'fechahora' },
    )
  }
  return base
})

function esMiGestion(inc: IncidenciaResumen | Fila): boolean {
  if (!esFuncionario.value) return false
  const ced = String(inc.cedulafuncionario ?? '')
  return !!ced && ced === sesion.usuario?.identificador
}

function coincideGlobal(texto: string): boolean {
  const q = ui.busqueda.trim().toLowerCase()
  return !q || texto.toLowerCase().includes(q)
}

const filasTabla = computed<Fila[]>(() =>
  incidencias.value
    .map((inc) => {
      const v = estadoVencimiento(inc.fecharesolucionvigente, inc.estatus)
      const cod = codigoIncidencia(inc.numeroreporte, inc.fechahoradeteccion)
      const tipoEtiq = inc.tipoobjeto === 'hito' ? 'Hito' : 'Tramo'
      const repNombre = inc.nombrereportante ? `${inc.nombrereportante} (${etiquetaTipoActorCorto(inc.tiporeportante)})` : `Usuario #${inc.idusuarioreporta}`
      const gestorTxt = inc.cedulafuncionario
        ? `${inc.nombregestor ?? inc.cedulafuncionario} (${inc.cedulafuncionario})`
        : '—'
      return {
        ...inc,
        codigo: cod,
        tipoetiqueta: tipoEtiq,
        severidadetiqueta: etiquetaSeveridad(inc.severidad),
        estatusetiqueta: etiquetaEstatusIncidencia(inc.estatus),
        vencimiento: v.texto,
        urgente: v.urgente,
        reportante: repNombre,
        gestor: gestorTxt,
      }
    })
    .filter((f) =>
      coincideGlobal(
        `${f.codigo} ${f.numeroreporte} ${f.objetoafectado} ${f.narrativa} ${f.severidad} ${f.estatus} ${f.estadohito ?? ''} ${f.codigovia ?? ''} ${f.reportante} ${f.gestor}`,
      ),
    ),
)

// ========================================================================= KPIs
const kpis = computed(() => {
  const total = incidencias.value.length
  const preliminares = incidencias.value.filter((i) => i.estatus === 'preliminar').length
  const activas = incidencias.value.filter((i) => i.estatus === 'activo').length
  const criticasActivas = incidencias.value.filter((i) => i.estatus === 'activo' && i.severidad === 'crítico').length
  const porVencer = incidencias.value.filter((i) => estadoVencimiento(i.fecharesolucionvigente, i.estatus).urgente).length
  const resueltas = incidencias.value.filter((i) => i.estatus === 'resuelto').length
  const totalProrrogas = incidencias.value.reduce((acc, i) => acc + Number(i.cantidadprorrogas ?? 0), 0)
  return { total, preliminares, activas, criticasActivas, porVencer, resueltas, totalProrrogas }
})

// ========================================================================= Cargas API
async function cargarCatalogosYRed() {
  const [catRes, viaRes, traRes] = await Promise.all([
    http.get('/b/catalogos'),
    http.get('/b/red-vial/vias'),
    http.get('/b/red-vial/tramos'),
  ])
  catalogos.value = catRes.data
  vias.value = viaRes.data
  tramos.value = traRes.data
}

async function cargarIncidencias() {
  const params: Record<string, string | boolean> = {}
  if (filtros.estatus) params.estatus = filtros.estatus
  if (filtros.severidad) params.severidad = filtros.severidad
  if (filtros.tipoObjeto) params.tipoObjeto = filtros.tipoObjeto
  if (filtros.codigoVia) params.codigoVia = filtros.codigoVia
  if (filtros.estadoHito) params.estadoHito = filtros.estadoHito
  if (filtros.soloMias) params.soloMias = true
  incidencias.value = (await http.get('/b/incidencias', { params })).data
}

async function refrescarTodo() {
  cargando.value = true
  error.value = ''
  try {
    await cargarCatalogosYRed()
    await cargarIncidencias()
  } catch (e) {
    error.value = mensajeError(e)
  } finally {
    cargando.value = false
  }
}

async function aplicarFiltros() {
  cargando.value = true
  error.value = ''
  try {
    await cargarIncidencias()
  } catch (e) {
    error.value = mensajeError(e)
  } finally {
    cargando.value = false
  }
}

function cambiarEstatus(est: TabEstatus) {
  filtros.estatus = est
  aplicarFiltros()
}

function limpiarFiltros() {
  filtros.estatus = ''
  filtros.severidad = ''
  filtros.tipoObjeto = ''
  filtros.codigoVia = ''
  filtros.estadoHito = ''
  filtros.soloMias = false
  aplicarFiltros()
}

// ========================================================================= Acciones y modales
function abrirDetalle(f: Fila) {
  modalDetalleId.value = Number(f.numeroreporte)
}

function abrirConfirmar(inc: IncidenciaResumen | IncidenciaDetalle | Fila) {
  modalDetalleId.value = null
  modalConfirmar.value = inc as IncidenciaResumen
}

function abrirProrroga(inc: IncidenciaResumen | IncidenciaDetalle | Fila) {
  modalDetalleId.value = null
  modalProrroga.value = inc as IncidenciaResumen
}

function solicitarDescartar(inc: IncidenciaResumen | IncidenciaDetalle | Fila) {
  const obj = inc as IncidenciaResumen
  modalDetalleId.value = null
  modalAccion.value = {
    tipo: 'descartar',
    incidencia: obj,
    titulo: `Descartar reporte preliminar ${codigoIncidencia(obj.numeroreporte, obj.fechahoradeteccion)}`,
    subtitulo: obj.objetoafectado,
    descripcion:
      'El reporte preliminar se registrará en GESTIONA y se cerrará inmediatamente como «resuelto» sin activar la incidencia ni borrar el registro histórico (REQ-B-06 / REQ-B-07).',
    textoBoton: 'Descartar reporte',
    claseBoton: 'peligro',
  }
}

function solicitarCerrar(inc: IncidenciaResumen | IncidenciaDetalle | Fila) {
  const obj = inc as IncidenciaResumen
  modalDetalleId.value = null
  const extraTramo =
    obj.tipoobjeto === 'tramo' && obj.severidad === 'crítico'
      ? ' Si no existen otras incidencias críticas activas en este tramo, PostgreSQL lo rehabilitará automáticamente a «habilitado».'
      : ''
  modalAccion.value = {
    tipo: 'cerrar',
    incidencia: obj,
    titulo: `Cerrar incidencia ${codigoIncidencia(obj.numeroreporte, obj.fechahoradeteccion)}`,
    subtitulo: `${obj.objetoafectado} · Vigente hasta ${fechaHora(obj.fecharesolucionvigente)}`,
    descripcion: `¿Confirmas que la incidencia ha sido solucionada? Se registrará FechaHoraCierre en GESTIONA y el estatus pasará a «resuelto».${extraTramo}`,
    textoBoton: 'Marcar como resuelta',
    claseBoton: 'verde',
  }
}

async function ejecutarAccion() {
  if (!modalAccion.value) return
  ejecutandoAccion.value = true
  try {
    const { tipo, incidencia } = modalAccion.value
    const { data } = await http.post(`/b/incidencias/${incidencia.numeroreporte}/${tipo}`)
    avisar(data?.mensaje ?? 'Operación aplicada con éxito.')
    modalAccion.value = null
    notificarCambioNotifs()
    await refrescarTodo()
  } catch (e) {
    avisar(mensajeError(e), 'error', 7000)
  } finally {
    ejecutandoAccion.value = false
  }
}

async function trasCrear() {
  modalReportar.value = false
  notificarCambioNotifs()
  await refrescarTodo()
}

async function trasConfirmar() {
  modalConfirmar.value = null
  notificarCambioNotifs()
  await refrescarTodo()
}

async function trasProrroga() {
  modalProrroga.value = null
  notificarCambioNotifs()
  await refrescarTodo()
}

onMounted(async () => {
  const qEst = String(route.query.estatus ?? '') as TabEstatus
  if (['preliminar', 'activo', 'resuelto'].includes(qEst)) {
    filtros.estatus = qEst
  }
  await refrescarTodo()
})
</script>

<template>
  <Teleport defer to="#acciones-barra">
    <button type="button" class="boton secundario" :disabled="cargando" @click="refrescarTodo">
      <Icono nombre="refrescar" :tam="15" />Actualizar
    </button>
    <button v-if="puedeReportar" type="button" class="boton" @click="modalReportar = true">
      <Icono nombre="incidencia" :tam="15" />Reportar incidencia
    </button>
  </Teleport>

  <div class="pila">
    <!-- Aviso contextual según permisos del rol -->
    <p v-if="!puedeReportar" class="aviso info">
      <Icono nombre="info" :tam="16" />
      <span>
        <b>Modo seguimiento (RR-B-10 / REQ-B-06):</b> puedes consultar incidencias, sus plazos vigentes y el historial inmutable de prórrogas.
        El reporte está habilitado para visitantes, guías y funcionarios; la validación, prórrogas y cierre corresponden exclusivamente a <code>rol_funcionario</code>.
      </span>
    </p>
    <p v-else-if="!esFuncionario" class="aviso info">
      <Icono nombre="info" :tam="16" />
      <span>
        <b>Reportes ciudadanos (REQ-B-06 / RR-B-11):</b> los reportes que registres nacen en estatus <b>«preliminar»</b> y se vuelven públicos al ser validados por un funcionario.
        Por política RLS ves incidencias activas, resueltas y tus propios reportes preliminares.
      </span>
    </p>

    <!-- KPIs -->
    <section class="kpis">
      <Kpi icono="incidencia" tono="azul" :valor="numero(kpis.total)" etiqueta="Incidencias listadas"
           :chip="`${kpis.totalProrrogas} prórrogas`" chip-tono="azul" />
      <Kpi icono="bandeja" :tono="kpis.preliminares > 0 ? 'morado' : 'verde'" :valor="numero(kpis.preliminares)"
           etiqueta="Preliminares por validar" />
      <Kpi icono="reloj" :tono="kpis.criticasActivas > 0 ? 'rojo' : 'naranja'" :valor="numero(kpis.activas)"
           etiqueta="Activas en curso"
           :chip="kpis.criticasActivas > 0 ? `${kpis.criticasActivas} críticas` : `${kpis.porVencer} por vencer`"
           :chip-tono="kpis.criticasActivas > 0 || kpis.porVencer > 0 ? 'rojo' : 'verde'" />
      <Kpi icono="check" tono="verde" :valor="numero(kpis.resueltas)" etiqueta="Resueltas / cerradas" />
    </section>

    <!-- Pestañas rápidas por estatus + filtros combinables -->
    <section class="tarjeta pila">
      <div class="fila entre envolver">
        <div class="segmento envolver-seg">
          <button type="button" :class="{ activo: filtros.estatus === '' }" @click="cambiarEstatus('')">
            Todas
          </button>
          <button type="button" :class="{ activo: filtros.estatus === 'preliminar' }" @click="cambiarEstatus('preliminar')">
            Preliminares
          </button>
          <button type="button" :class="{ activo: filtros.estatus === 'activo' }" @click="cambiarEstatus('activo')">
            Activas
          </button>
          <button type="button" :class="{ activo: filtros.estatus === 'resuelto' }" @click="cambiarEstatus('resuelto')">
            Resueltas
          </button>
        </div>

        <label v-if="puedeReportar" class="interruptor">
          <input v-model="filtros.soloMias" type="checkbox" @change="aplicarFiltros" />
          <span class="pista" />
          {{ esFuncionario ? 'Solo las que gestiono' : 'Solo mis reportes' }}
        </label>
      </div>

      <form class="filtros-inc" @submit.prevent="aplicarFiltros">
        <div class="campo">
          <label>Severidad</label>
          <select v-model="filtros.severidad">
            <option value="">Todas</option>
            <option v-for="s in catalogos?.severidadesIncidencia ?? ['bajo', 'medio', 'crítico']" :key="s" :value="s">
              {{ s }}
            </option>
          </select>
        </div>

        <div class="campo">
          <label>Objeto afectado</label>
          <select v-model="filtros.tipoObjeto">
            <option value="">Hitos y tramos</option>
            <option value="hito">Solo hitos turísticos</option>
            <option value="tramo">Solo tramos viales</option>
          </select>
        </div>

        <div class="campo">
          <label>Vía (si aplica a tramo)</label>
          <select v-model="filtros.codigoVia" :disabled="filtros.tipoObjeto === 'hito'">
            <option value="">Todas las vías</option>
            <option v-for="v in vias" :key="v.codigovia" :value="v.codigovia">
              {{ v.codigovia }} · {{ v.nombre }}
            </option>
          </select>
        </div>

        <div class="campo">
          <label>Estado (si aplica a hito)</label>
          <select v-model="filtros.estadoHito" :disabled="filtros.tipoObjeto === 'tramo'">
            <option value="">Todos los estados</option>
            <option v-for="est in catalogos?.estados ?? []" :key="est" :value="est">{{ est }}</option>
          </select>
        </div>

        <div class="fila botones-f">
          <button type="submit" class="boton" :disabled="cargando"><Icono nombre="buscar" :tam="14" />Filtrar</button>
          <button type="button" class="boton secundario" :disabled="cargando" @click="limpiarFiltros">Limpiar</button>
        </div>
      </form>
    </section>

    <p v-if="error" class="aviso error" role="alert">
      <Icono nombre="incidencia" :tam="16" /><span>{{ error }}</span>
    </p>

    <!-- Tabla principal con TablaDatos (búsqueda, ordenamiento, paginado, CSV/PDF) -->
    <section class="tarjeta">
      <div class="tarjeta-cab">
        <div>
          <h2><Icono nombre="incidencia" :tam="15" /> Registro y seguimiento de incidencias (M-43 / M-44 · REQ-B-06..08)</h2>
          <small>
            Se resaltan incidencias activas con severidad crítica o con plazo vencido / próximo a vencer (≤ 3 días). Sin eliminación física para preservar trazabilidad histórica.
          </small>
        </div>
      </div>

      <p v-if="cargando" class="cargando">Consultando incidencias…</p>
      <TablaDatos
        v-else
        :filas="filasTabla"
        :columnas="columnas"
        titulo="RutasVenezuela_incidencias"
        :resaltar="(f) => f.estatus === 'activo' && (f.severidad === 'crítico' || Boolean(f.urgente))"
      >
        <template #acciones="{ fila }">
          <div class="fila acc-celda">
            <button type="button" class="boton secundario peq-btn" title="Ver ficha completa e historial de prórrogas (M-44)" @click="abrirDetalle(fila)">
              <Icono nombre="ojo" :tam="13" />Detalle
            </button>

            <template v-if="esFuncionario && fila.estatus === 'preliminar'">
              <button type="button" class="boton verde peq-btn" title="Confirmar y activar incidencia (REQ-B-07)" @click="abrirConfirmar(fila)">
                <Icono nombre="check" :tam="13" />Validar
              </button>
              <button type="button" class="boton peligro peq-btn" title="Descartar reporte preliminar" @click="solicitarDescartar(fila)">
                <Icono nombre="x" :tam="13" />
              </button>
            </template>

            <template v-else-if="esFuncionario && fila.estatus === 'activo' && esMiGestion(fila)">
              <button type="button" class="boton secundario peq-btn" title="Registrar prórroga inmutable (REQ-B-08)" @click="abrirProrroga(fila)">
                <Icono nombre="prorroga" :tam="13" />Prórroga
              </button>
              <button type="button" class="boton verde peq-btn" title="Cerrar y marcar como resuelta (REQ-B-07)" @click="solicitarCerrar(fila)">
                <Icono nombre="check" :tam="13" />Cerrar
              </button>
            </template>
          </div>
        </template>
      </TablaDatos>
    </section>

    <!-- Modales de M-43 / M-44 -->
    <IncidenciaReporteModal
      v-if="modalReportar"
      :catalogos="catalogos"
      :tramos="tramos"
      @cerrar="modalReportar = false"
      @creada="trasCrear"
    />

    <IncidenciaDetalleModal
      v-if="modalDetalleId !== null"
      :numero-reporte="modalDetalleId"
      @cerrar="modalDetalleId = null"
      @confirmar="abrirConfirmar"
      @descartar="solicitarDescartar"
      @prorrogar="abrirProrroga"
      @cerrar-incidencia="solicitarCerrar"
    />

    <IncidenciaConfirmarModal
      v-if="modalConfirmar"
      :incidencia="modalConfirmar"
      :catalogos="catalogos"
      @cerrar="modalConfirmar = null"
      @confirmada="trasConfirmar"
    />

    <IncidenciaProrrogaModal
      v-if="modalProrroga"
      :incidencia="modalProrroga"
      @cerrar="modalProrroga = null"
      @registrada="trasProrroga"
    />

    <!-- Confirmación de descarte / cierre -->
    <Modal
      v-if="modalAccion"
      :ancho="500"
      :titulo="modalAccion.titulo"
      :subtitulo="modalAccion.subtitulo"
      @cerrar="modalAccion = null"
    >
      <p class="peq">{{ modalAccion.descripcion }}</p>
      <template #pie>
        <button type="button" class="boton secundario" :disabled="ejecutandoAccion" @click="modalAccion = null">Cancelar</button>
        <button type="button" class="boton" :class="modalAccion.claseBoton" :disabled="ejecutandoAccion" @click="ejecutarAccion">
          <Icono :nombre="modalAccion.tipo === 'descartar' ? 'x' : 'check'" :tam="14" />
          {{ ejecutandoAccion ? 'Procesando…' : modalAccion.textoBoton }}
        </button>
      </template>
    </Modal>
  </div>
</template>

<style scoped>
.envolver-seg { display: flex; flex-wrap: wrap; gap: 4px; }
.filtros-inc { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)) auto; gap: 10px; align-items: end; }
.botones-f { gap: 6px; }
.acc-celda { gap: 4px; flex-wrap: nowrap; }
.peq-btn { padding: 5px 8px; font-size: 11.5px; }
@media (max-width: 1120px) { .filtros-inc { grid-template-columns: repeat(2, minmax(0, 1fr)); } .botones-f { grid-column: 1 / -1; justify-content: flex-end; } }
@media (max-width: 680px) { .filtros-inc { grid-template-columns: 1fr; } }
</style>
