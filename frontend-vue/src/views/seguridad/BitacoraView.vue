<script setup lang="ts">
// Capa 3 · Pantalla de la Bitácora de Auditoría · Autoría: Aaron Rojas
// Acceso exclusivo para Administrador (rol_admin) y Auditor (rol_auditor).
// Muestra cada alta, cambio y borrado de las 46 tablas + intentos de login (exitosos y fallidos),
// con filtros combinables, paginado en servidor, exportacion CSV/PDF y comparador Antes vs. Despues.
import { computed, onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { fechaHora, isoFecha, numero } from '@/lib/formato'
import Kpi from '@/components/Kpi.vue'
import Modal from '@/components/Modal.vue'
import Icono from '@/components/Icono.vue'

interface RegistroBitacora {
  idbitacora: number
  fechahora: string
  modulo: string
  tablaafectada: string
  operacion: 'INSERT' | 'UPDATE' | 'DELETE' | 'LOGIN_OK' | 'LOGIN_FALLIDO'
  idusuarioapp: number | null
  tipoactor: string | null
  identificador: string | null
  rolbd: string
  usuariobd: string
  ipcliente: string | null
  claveregistro: string | null
  datosantes: string | null
  datosdespues: string | null
  detalle: string | null
}

interface ResumenBitacora {
  kpis: {
    total: number
    altas: number
    cambios: number
    borrados: number
    loginsexitosos: number
    loginsfallidos: number
    ultimas24h: number
    ultimoevento: string | null
  }
  modulos: string[]
  tablas: string[]
  actores: string[]
  operaciones: string[]
}

const filtros = reactive({
  modulo: '',
  tabla: '',
  operacion: '',
  tipoActor: '',
  identificador: '',
  desde: '',
  hasta: '',
  texto: '',
})

const pagina = ref(1)
const tamano = ref(25)
const total = ref(0)
const ordenCampo = ref<string>('fechahora')
const ordenDir = ref<'asc' | 'desc'>('desc')
const filas = ref<RegistroBitacora[]>([])
const resumen = ref<ResumenBitacora | null>(null)
const cargando = ref(false)
const error = ref('')

// Modal de inspección Antes / Después
const seleccionada = ref<RegistroBitacora | null>(null)
const vistaModal = ref<'diff' | 'json'>('diff')

const totalPaginas = computed(() => Math.max(1, Math.ceil(total.value / tamano.value)))
const esSoloAuditor = computed(() => sesion.usuario?.tipoActor === 'auditor')

const ETIQUETA_OP: Record<string, { texto: string; tono: string }> = {
  INSERT: { texto: 'Alta (INSERT)', tono: 'verde' },
  UPDATE: { texto: 'Cambio (UPDATE)', tono: 'azul' },
  DELETE: { texto: 'Borrado (DELETE)', tono: 'rojo' },
  LOGIN_OK: { texto: 'Login exitoso', tono: 'cielo' },
  LOGIN_FALLIDO: { texto: 'Login fallido', tono: 'naranja' },
}

async function cargarResumen() {
  try {
    resumen.value = (await http.get('/auditoria/resumen')).data
  } catch (e) {
    error.value = mensajeError(e)
  }
}

async function cargarBitacora(irAPagina?: number) {
  if (irAPagina !== undefined) pagina.value = irAPagina
  cargando.value = true
  error.value = ''
  try {
    const params: Record<string, string | number> = {
      pagina: pagina.value,
      tamano: tamano.value,
      orden: ordenCampo.value,
      direccion: ordenDir.value,
    }
    if (filtros.modulo) params.modulo = filtros.modulo
    if (filtros.tabla) params.tabla = filtros.tabla
    if (filtros.operacion) params.operacion = filtros.operacion
    if (filtros.tipoActor) params.tipoActor = filtros.tipoActor
    if (filtros.identificador.trim()) params.identificador = filtros.identificador.trim()
    if (filtros.desde) params.desde = filtros.desde
    if (filtros.hasta) params.hasta = filtros.hasta
    if (filtros.texto.trim()) params.texto = filtros.texto.trim()

    const { data } = await http.get('/auditoria/bitacora', { params })
    filas.value = data.filas ?? []
    total.value = Number(data.total ?? 0)
  } catch (e) {
    error.value = mensajeError(e)
    filas.value = []
  } finally {
    cargando.value = false
  }
}

async function refrescar() {
  await Promise.all([cargarResumen(), cargarBitacora()])
}

function ordenarPor(campo: string) {
  if (ordenCampo.value === campo) {
    ordenDir.value = ordenDir.value === 'asc' ? 'desc' : 'asc'
  } else {
    ordenCampo.value = campo
    ordenDir.value = campo === 'fechahora' || campo === 'idbitacora' ? 'desc' : 'asc'
  }
  cargarBitacora(1)
}

function ariaOrden(campo: string): 'ascending' | 'descending' | 'none' {
  if (ordenCampo.value !== campo) return 'none'
  return ordenDir.value === 'asc' ? 'ascending' : 'descending'
}

function limpiarFiltros() {
  filtros.modulo = ''
  filtros.tabla = ''
  filtros.operacion = ''
  filtros.tipoActor = ''
  filtros.identificador = ''
  filtros.desde = ''
  filtros.hasta = ''
  filtros.texto = ''
  ordenCampo.value = 'fechahora'
  ordenDir.value = 'desc'
  cargarBitacora(1)
}

function filtroRapido(tipo: 'todos' | 'fallidos' | 'borrados' | 'cambios' | 'hoy') {
  limpiarSinCargar()
  if (tipo === 'fallidos') filtros.operacion = 'LOGIN_FALLIDO'
  else if (tipo === 'borrados') filtros.operacion = 'DELETE'
  else if (tipo === 'cambios') filtros.operacion = 'UPDATE'
  else if (tipo === 'hoy') {
    const hoy = isoFecha(new Date())
    filtros.desde = hoy
    filtros.hasta = hoy
  }
  cargarBitacora(1)
}

function limpiarSinCargar() {
  filtros.modulo = ''
  filtros.tabla = ''
  filtros.operacion = ''
  filtros.tipoActor = ''
  filtros.identificador = ''
  filtros.desde = ''
  filtros.hasta = ''
  filtros.texto = ''
}

function abrirDetalle(r: RegistroBitacora) {
  seleccionada.value = r
  vistaModal.value = 'diff'
}

function parseJson(texto: string | null): Record<string, unknown> | null {
  if (!texto) return null
  try {
    return JSON.parse(texto) as Record<string, unknown>
  } catch {
    return null
  }
}

function formatearJson(texto: string | null): string {
  const obj = parseJson(texto)
  if (!obj) return texto ?? '—'
  return JSON.stringify(obj, null, 2)
}

function mostrarValor(v: unknown): string {
  if (v === null || v === undefined) return 'NULL'
  if (typeof v === 'boolean') return v ? 'Sí' : 'No'
  if (typeof v === 'object') return JSON.stringify(v)
  return String(v)
}

interface FilaDiff {
  campo: string
  antes: string
  despues: string
  estado: 'igual' | 'cambiado' | 'nuevo' | 'eliminado'
}

const filasDiff = computed<FilaDiff[]>(() => {
  if (!seleccionada.value) return []
  const a = parseJson(seleccionada.value.datosantes)
  const d = parseJson(seleccionada.value.datosdespues)
  const claves = Array.from(new Set([...Object.keys(a ?? {}), ...Object.keys(d ?? {})])).sort()
  return claves.map((k) => {
    const tieneA = a !== null && k in a
    const tieneD = d !== null && k in d
    const va = tieneA ? mostrarValor(a[k]) : '—'
    const vd = tieneD ? mostrarValor(d[k]) : '—'
    let estado: FilaDiff['estado'] = 'igual'
    if (!tieneA && tieneD) estado = 'nuevo'
    else if (tieneA && !tieneD) estado = 'eliminado'
    else if (va !== vd) estado = 'cambiado'
    return { campo: k, antes: va, despues: vd, estado }
  })
})

function exportarCSV() {
  const esc = (s: unknown) => `"${String(s ?? '').replace(/"/g, '""')}"`
  const encabezados = [
    'ID', 'FechaHora', 'Modulo', 'Tabla', 'Operacion', 'TipoActor',
    'Identificador', 'RolBD', 'UsuarioBD', 'IP', 'ClaveRegistro', 'Detalle',
    'DatosAntes', 'DatosDespues',
  ]
  const lineas = [encabezados.map(esc).join(';')]
  for (const r of filas.value) {
    lineas.push([
      r.idbitacora, r.fechahora, r.modulo, r.tablaafectada, r.operacion, r.tipoactor,
      r.identificador, r.rolbd, r.usuariobd, r.ipcliente, r.claveregistro, r.detalle,
      r.datosantes, r.datosdespues,
    ].map(esc).join(';'))
  }
  const blob = new Blob(['\uFEFF' + lineas.join('\n')], { type: 'text/csv;charset=utf-8' })
  const a = document.createElement('a')
  a.href = URL.createObjectURL(blob)
  a.download = `bitacora_auditoria_${isoFecha(new Date())}.csv`
  a.click()
  URL.revokeObjectURL(a.href)
}

function exportarPDF() {
  window.print()
}

onMounted(refrescar)
</script>

<template>
  <Teleport to="#acciones-barra">
    <button class="boton secundario" :disabled="cargando" @click="refrescar">
      <Icono nombre="refrescar" :tam="15" />Actualizar
    </button>
    <button class="boton secundario" :disabled="!filas.length" @click="exportarCSV">
      <Icono nombre="descargar" :tam="15" />CSV
    </button>
    <button class="boton" :disabled="!filas.length" @click="exportarPDF">
      <Icono nombre="impresora" :tam="15" />Exportar PDF
    </button>
  </Teleport>

  <div class="pila bitacora-pagina">
    <!-- Encabezado solo para impresión -->
    <header class="solo-imprimir imp-cab">
      <h1>RutasVenezuela · Bitácora de Auditoría (Capa 3)</h1>
      <p>Generado por {{ sesion.usuario?.nombre }} ({{ sesion.usuario?.rolBd }}) · {{ total }} registros encontrados</p>
    </header>

    <!-- Banner informativo de inmutabilidad -->
    <div class="aviso info no-imprimir">
      <Icono nombre="escudo" :tam="17" />
      <div>
        <strong>Bitácora inmutable · Cobertura total (46 tablas + inicios de sesión)</strong>
        <p class="peq">
          Cada <code>INSERT</code>, <code>UPDATE</code> y <code>DELETE</code> de los módulos A, B y C, así como cada intento de inicio de sesión
          (exitoso o fallido), se registra automáticamente mediante triggers en PostgreSQL. Ningún rol puede editar ni eliminar registros.
          <span v-if="esSoloAuditor"> Tu sesión (<code>rol_auditor</code>) tiene acceso exclusivo de solo lectura a esta bitácora.</span>
        </p>
      </div>
    </div>

    <!-- KPIs de auditoría -->
    <section v-if="resumen" class="kpis">
      <Kpi icono="escudo" :valor="numero(resumen.kpis.total)" etiqueta="Eventos totales" tono="azul"
           :chip="`${numero(resumen.kpis.ultimas24h)} en 24h`" chip-tono="azul" />
      <Kpi icono="mas" :valor="numero(resumen.kpis.altas)" etiqueta="Altas (INSERT)" tono="verde" />
      <Kpi icono="editar" :valor="numero(resumen.kpis.cambios)" etiqueta="Cambios (UPDATE)" tono="cielo" />
      <Kpi icono="borrar" :valor="numero(resumen.kpis.borrados)" etiqueta="Borrados (DELETE)" tono="rojo" />
      <Kpi icono="check" :valor="numero(resumen.kpis.loginsexitosos)" etiqueta="Logins exitosos" tono="morado" />
      <Kpi icono="incidencia" :valor="numero(resumen.kpis.loginsfallidos)" etiqueta="Logins fallidos" tono="naranja" />
    </section>

    <!-- Panel de filtros -->
    <section class="tarjeta no-imprimir">
      <div class="tarjeta-cab">
        <div>
          <h2><Icono nombre="filtro" :tam="15" /> Filtros de auditoría</h2>
          <small>Combina criterios para investigar actividad por módulo, tabla, operación, usuario o fecha.</small>
        </div>
        <div class="fila envolver rapidos">
          <button type="button" class="chip borde rapido" @click="filtroRapido('todos')">Todos</button>
          <button type="button" class="chip naranja rapido" @click="filtroRapido('fallidos')">Logins fallidos</button>
          <button type="button" class="chip rojo rapido" @click="filtroRapido('borrados')">Borrados</button>
          <button type="button" class="chip azul rapido" @click="filtroRapido('cambios')">Cambios</button>
          <button type="button" class="chip cielo rapido" @click="filtroRapido('hoy')">Solo hoy</button>
        </div>
      </div>

      <form class="rejilla-filtros" @submit.prevent="cargarBitacora(1)">
        <div class="campo">
          <label for="f-modulo">Módulo</label>
          <select id="f-modulo" v-model="filtros.modulo">
            <option value="">Todos los módulos</option>
            <option v-for="m in resumen?.modulos ?? ['Módulo A', 'Módulo B', 'Módulo C', 'Seguridad']" :key="m" :value="m">{{ m }}</option>
          </select>
        </div>

        <div class="campo">
          <label for="f-tabla">Tabla afectada</label>
          <select id="f-tabla" v-model="filtros.tabla">
            <option value="">Todas las tablas</option>
            <option v-for="t in resumen?.tablas ?? []" :key="t" :value="t">{{ t }}</option>
          </select>
        </div>

        <div class="campo">
          <label for="f-op">Operación</label>
          <select id="f-op" v-model="filtros.operacion">
            <option value="">Todas</option>
            <option value="INSERT">INSERT (Alta)</option>
            <option value="UPDATE">UPDATE (Cambio)</option>
            <option value="DELETE">DELETE (Borrado)</option>
            <option value="LOGIN_OK">LOGIN_OK (Exitoso)</option>
            <option value="LOGIN_FALLIDO">LOGIN_FALLIDO (Fallido)</option>
          </select>
        </div>

        <div class="campo">
          <label for="f-actor">Tipo de actor</label>
          <select id="f-actor" v-model="filtros.tipoActor">
            <option value="">Todos</option>
            <option v-for="a in resumen?.actores ?? []" :key="a" :value="a">{{ a }}</option>
          </select>
        </div>

        <div class="campo">
          <label for="f-ident">Identificador (cédula / RIF / usuario)</label>
          <input id="f-ident" v-model="filtros.identificador" placeholder="Ej. V-19456321 o admin" />
        </div>

        <div class="campo">
          <label for="f-desde">Desde</label>
          <input id="f-desde" v-model="filtros.desde" type="date" />
        </div>

        <div class="campo">
          <label for="f-hasta">Hasta</label>
          <input id="f-hasta" v-model="filtros.hasta" type="date" />
        </div>

        <div class="campo">
          <label for="f-texto">Buscar en detalle / JSON</label>
          <input id="f-texto" v-model="filtros.texto" placeholder="Clave, texto antes o después…" />
        </div>

        <div class="fila botones-filtro">
          <button type="submit" class="boton" :disabled="cargando">
            <Icono nombre="buscar" :tam="15" />Aplicar filtros
          </button>
          <button type="button" class="boton secundario" :disabled="cargando" @click="limpiarFiltros">
            Limpiar
          </button>
        </div>
      </form>
    </section>

    <p v-if="error" class="aviso error" role="alert"><Icono nombre="incidencia" :tam="16" /><span>{{ error }}</span></p>

    <!-- Tabla de eventos -->
    <section class="tarjeta">
      <div class="tarjeta-cab">
        <div>
          <h2>Registro cronológico de eventos</h2>
          <small>
            Mostrando {{ filas.length }} de {{ numero(total) }} eventos
            <span v-if="resumen?.kpis.ultimoevento"> · Último evento: {{ fechaHora(resumen.kpis.ultimoevento) }}</span>
          </small>
        </div>
        <label class="fila peq no-imprimir">
          <span class="tenue">Por página</span>
          <select v-model.number="tamano" class="entrada tam-sel" @change="cargarBitacora(1)">
            <option :value="15">15</option>
            <option :value="25">25</option>
            <option :value="50">50</option>
            <option :value="100">100</option>
          </select>
        </label>
      </div>

      <p v-if="cargando" class="cargando">Consultando la bitácora de auditoría…</p>

      <div v-else class="tabla-marco">
        <table class="tabla">
          <thead>
            <tr>
              <th class="ordenable" :class="{ activo: ordenCampo === 'idbitacora' }" :aria-sort="ariaOrden('idbitacora')"
                  tabindex="0" @click="ordenarPor('idbitacora')" @keydown.enter.prevent="ordenarPor('idbitacora')" @keydown.space.prevent="ordenarPor('idbitacora')">
                # <span class="ind-orden">{{ ordenCampo === 'idbitacora' ? (ordenDir === 'asc' ? '▲' : '▼') : '⇅' }}</span>
              </th>
              <th class="ordenable" :class="{ activo: ordenCampo === 'fechahora' }" :aria-sort="ariaOrden('fechahora')"
                  tabindex="0" @click="ordenarPor('fechahora')" @keydown.enter.prevent="ordenarPor('fechahora')" @keydown.space.prevent="ordenarPor('fechahora')">
                Fecha y hora <span class="ind-orden">{{ ordenCampo === 'fechahora' ? (ordenDir === 'asc' ? '▲' : '▼') : '⇅' }}</span>
              </th>
              <th class="ordenable" :class="{ activo: ordenCampo === 'modulo' }" :aria-sort="ariaOrden('modulo')"
                  tabindex="0" @click="ordenarPor('modulo')" @keydown.enter.prevent="ordenarPor('modulo')" @keydown.space.prevent="ordenarPor('modulo')">
                Módulo <span class="ind-orden">{{ ordenCampo === 'modulo' ? (ordenDir === 'asc' ? '▲' : '▼') : '⇅' }}</span>
              </th>
              <th class="ordenable" :class="{ activo: ordenCampo === 'tablaafectada' }" :aria-sort="ariaOrden('tablaafectada')"
                  tabindex="0" @click="ordenarPor('tablaafectada')" @keydown.enter.prevent="ordenarPor('tablaafectada')" @keydown.space.prevent="ordenarPor('tablaafectada')">
                Tabla <span class="ind-orden">{{ ordenCampo === 'tablaafectada' ? (ordenDir === 'asc' ? '▲' : '▼') : '⇅' }}</span>
              </th>
              <th class="ordenable" :class="{ activo: ordenCampo === 'operacion' }" :aria-sort="ariaOrden('operacion')"
                  tabindex="0" @click="ordenarPor('operacion')" @keydown.enter.prevent="ordenarPor('operacion')" @keydown.space.prevent="ordenarPor('operacion')">
                Operación <span class="ind-orden">{{ ordenCampo === 'operacion' ? (ordenDir === 'asc' ? '▲' : '▼') : '⇅' }}</span>
              </th>
              <th class="ordenable" :class="{ activo: ordenCampo === 'identificador' }" :aria-sort="ariaOrden('identificador')"
                  tabindex="0" @click="ordenarPor('identificador')" @keydown.enter.prevent="ordenarPor('identificador')" @keydown.space.prevent="ordenarPor('identificador')">
                Quién (Actor / ID) <span class="ind-orden">{{ ordenCampo === 'identificador' ? (ordenDir === 'asc' ? '▲' : '▼') : '⇅' }}</span>
              </th>
              <th class="ordenable" :class="{ activo: ordenCampo === 'rolbd' }" :aria-sort="ariaOrden('rolbd')"
                  tabindex="0" @click="ordenarPor('rolbd')" @keydown.enter.prevent="ordenarPor('rolbd')" @keydown.space.prevent="ordenarPor('rolbd')">
                Rol BD <span class="ind-orden">{{ ordenCampo === 'rolbd' ? (ordenDir === 'asc' ? '▲' : '▼') : '⇅' }}</span>
              </th>
              <th class="ordenable oculto-movil" :class="{ activo: ordenCampo === 'ipcliente' }" :aria-sort="ariaOrden('ipcliente')"
                  tabindex="0" @click="ordenarPor('ipcliente')" @keydown.enter.prevent="ordenarPor('ipcliente')" @keydown.space.prevent="ordenarPor('ipcliente')">
                IP <span class="ind-orden">{{ ordenCampo === 'ipcliente' ? (ordenDir === 'asc' ? '▲' : '▼') : '⇅' }}</span>
              </th>
              <th class="ordenable" :class="{ activo: ordenCampo === 'claveregistro' }" :aria-sort="ariaOrden('claveregistro')"
                  tabindex="0" @click="ordenarPor('claveregistro')" @keydown.enter.prevent="ordenarPor('claveregistro')" @keydown.space.prevent="ordenarPor('claveregistro')">
                Registro / Detalle <span class="ind-orden">{{ ordenCampo === 'claveregistro' ? (ordenDir === 'asc' ? '▲' : '▼') : '⇅' }}</span>
              </th>
              <th class="no-imprimir">Datos</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="r in filas" :key="r.idbitacora"
                :class="{ alerta: r.operacion === 'LOGIN_FALLIDO', borrado: r.operacion === 'DELETE' }">
              <td class="mono tenue">{{ r.idbitacora }}</td>
              <td class="mono fecha-col">{{ fechaHora(r.fechahora) }}</td>
              <td><span class="chip borde">{{ r.modulo }}</span></td>
              <td class="mono fuerte">{{ r.tablaafectada }}</td>
              <td>
                <span class="chip punto" :class="ETIQUETA_OP[r.operacion]?.tono ?? ''">
                  {{ ETIQUETA_OP[r.operacion]?.texto ?? r.operacion }}
                </span>
              </td>
              <td>
                <div class="quien">
                  <strong>{{ r.identificador || '—' }}</strong>
                  <small class="tenue">{{ r.tipoactor || 'sistema' }}<span v-if="r.idusuarioapp"> · #{{ r.idusuarioapp }}</span></small>
                </div>
              </td>
              <td class="mono peq">{{ r.rolbd }}</td>
              <td class="mono peq tenue oculto-movil">{{ r.ipcliente || '—' }}</td>
              <td class="detalle-col">
                <div class="fuerte peq">{{ r.claveregistro || '—' }}</div>
                <small class="tenue">{{ r.detalle }}</small>
              </td>
              <td class="no-imprimir">
                <button type="button" class="boton secundario peq-btn" @click="abrirDetalle(r)">
                  <Icono nombre="vista" :tam="14" />Ver
                </button>
              </td>
            </tr>
            <tr v-if="!filas.length">
              <td colspan="10" class="vacio">No se encontraron eventos en la bitácora con los filtros actuales.</td>
            </tr>
          </tbody>
        </table>
      </div>

      <!-- Paginado en servidor -->
      <div class="fila entre paginado no-imprimir">
        <span class="peq tenue">Página {{ pagina }} de {{ totalPaginas }} ({{ numero(total) }} eventos)</span>
        <div class="fila">
          <button class="boton secundario" :disabled="pagina <= 1 || cargando" @click="cargarBitacora(pagina - 1)">
            ‹ Anterior
          </button>
          <button class="boton secundario" :disabled="pagina >= totalPaginas || cargando" @click="cargarBitacora(pagina + 1)">
            Siguiente ›
          </button>
        </div>
      </div>
    </section>

    <!-- Modal comparador Antes vs. Después -->
    <Modal v-if="seleccionada" :ancho="780"
           :titulo="`Evento #${seleccionada.idbitacora} · ${seleccionada.operacion} en ${seleccionada.tablaafectada}`"
           :subtitulo="`${fechaHora(seleccionada.fechahora)} · ${seleccionada.modulo}`"
           @cerrar="seleccionada = null">
      <div class="pila">
        <div class="meta-grid">
          <div><small>Actor</small><strong>{{ seleccionada.tipoactor || 'sistema' }}</strong></div>
          <div><small>Identificador</small><strong class="mono">{{ seleccionada.identificador || '—' }}</strong></div>
          <div><small>Rol BD (SET ROLE)</small><strong class="mono">{{ seleccionada.rolbd }}</strong></div>
          <div><small>Cuenta BD</small><strong class="mono">{{ seleccionada.usuariobd }}</strong></div>
          <div><small>IP cliente</small><strong class="mono">{{ seleccionada.ipcliente || '—' }}</strong></div>
          <div><small>Clave afectada</small><strong class="mono">{{ seleccionada.claveregistro || '—' }}</strong></div>
        </div>

        <p v-if="seleccionada.detalle" class="aviso info peq">
          <Icono nombre="info" :tam="15" /><span>{{ seleccionada.detalle }}</span>
        </p>

        <div class="fila entre">
          <h3>Estado del dato (antes y después)</h3>
          <div class="segmento">
            <button type="button" :class="{ activo: vistaModal === 'diff' }" @click="vistaModal = 'diff'">Comparador</button>
            <button type="button" :class="{ activo: vistaModal === 'json' }" @click="vistaModal = 'json'">JSON completo</button>
          </div>
        </div>

        <!-- Comparador por campo -->
        <div v-if="vistaModal === 'diff'" class="tabla-marco">
          <table class="tabla">
            <thead>
              <tr>
                <th>Campo</th>
                <th>Antes</th>
                <th>Después</th>
              </tr>
            </thead>
            <tbody>
              <tr v-for="d in filasDiff" :key="d.campo" :class="`diff-${d.estado}`">
                <td class="mono fuerte">{{ d.campo }}</td>
                <td class="mono peq">{{ d.antes }}</td>
                <td class="mono peq">{{ d.despues }}</td>
              </tr>
              <tr v-if="!filasDiff.length">
                <td colspan="3" class="vacio">Este evento no contiene instantáneas de datos.</td>
              </tr>
            </tbody>
          </table>
        </div>

        <!-- JSON crudo -->
        <div v-else class="json-doble">
          <div>
            <p class="etq">Antes (DatosAntes)</p>
            <pre class="json-caja">{{ formatearJson(seleccionada.datosantes) }}</pre>
          </div>
          <div>
            <p class="etq">Después (DatosDespues)</p>
            <pre class="json-caja">{{ formatearJson(seleccionada.datosdespues) }}</pre>
          </div>
        </div>
      </div>

      <template #pie>
        <button type="button" class="boton secundario" @click="seleccionada = null">Cerrar</button>
      </template>
    </Modal>
  </div>
</template>

<style scoped>
.imp-cab { margin-bottom: 12px; border-bottom: 1px solid var(--borde); padding-bottom: 8px; }
.imp-cab p { color: var(--tenue); font-size: 12px; margin-top: 3px; }
.rapidos { gap: 6px; }
.rapido { border: 0; cursor: pointer; }
.rapido:hover { filter: brightness(.95); }
.rejilla-filtros { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 12px; align-items: end; }
.botones-filtro { grid-column: 1 / -1; justify-content: flex-end; }
.tam-sel { width: auto; padding: 5px 8px; }
th.ordenable { cursor: pointer; user-select: none; transition: color .12s, background .12s; }
th.ordenable:hover { color: var(--primario); background: #f1f4fb; }
th.ordenable.activo { color: var(--primario); }
.ind-orden { margin-left: 4px; font-size: 10px; opacity: .45; }
th.ordenable.activo .ind-orden, th.ordenable:hover .ind-orden { opacity: 1; }
.fecha-col { white-space: nowrap; }
.quien { display: flex; flex-direction: column; line-height: 1.25; }
.quien strong { font-size: 12.5px; }
.detalle-col { max-width: 280px; }
.peq-btn { padding: 5px 10px; font-size: 12px; }
.paginado { margin-top: 12px; }
tr.alerta td { background: #fff8ee; }
tr.borrado td { background: #fff5f5; }

.meta-grid { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 10px; padding: 12px;
  border-radius: 10px; background: #f8f9fc; border: 1px solid var(--borde); }
.meta-grid small { display: block; font-size: 11px; color: var(--tenue); }
.meta-grid strong { font-size: 12.5px; word-break: break-word; }

tr.diff-cambiado td { background: #fff7e6; }
tr.diff-nuevo td { background: #eefbf2; }
tr.diff-eliminado td { background: #fdeeee; }

.json-doble { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; }
.json-caja { margin: 6px 0 0; padding: 12px; border-radius: 10px; background: #0f172a; color: #e2e8f0;
  font-family: ui-monospace, 'SFMono-Regular', Consolas, monospace; font-size: 11.5px; overflow: auto; max-height: 320px; }

@media (max-width: 1100px) { .rejilla-filtros { grid-template-columns: repeat(2, minmax(0, 1fr)); } }
@media (max-width: 680px) {
  .rejilla-filtros, .meta-grid, .json-doble { grid-template-columns: 1fr; }
}
</style>
