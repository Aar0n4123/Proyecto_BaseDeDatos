<script setup lang="ts">
// M-10 · CON-02 · Rutas de una categoría en un estado o municipio · Autoría: Aaron Rojas
import { computed, onMounted, ref, watch } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { numero } from '@/lib/formato'
import type { Columna } from '@/config/reportes'
import { duracionTexto, type CatalogosB, type Fila, type RutaClave } from '@/lib/moduloB'
import TablaDatos from '@/components/TablaDatos.vue'
import Kpi from '@/components/Kpi.vue'
import Icono from '@/components/Icono.vue'

const props = defineProps<{ catalogos: CatalogosB | null }>()
const emit = defineEmits<{
  abrirCalculadora: [clave: RutaClave]
  abrirServicios: [clave: RutaClave]
  abrirParadas: [clave: RutaClave]
}>()

const categoria = ref('')
const estado = ref('')
const municipio = ref('')
const filas = ref<Fila[]>([])
const cargando = ref(false)
const consultado = ref(false)

const municipiosFiltrados = computed(() => {
  const todos = props.catalogos?.municipios ?? []
  if (!estado.value) return todos
  return todos.filter((m) => m.nombreestado === estado.value)
})

watch(estado, () => {
  if (municipio.value && !municipiosFiltrados.value.some((m) => m.nombremunicipio === municipio.value)) {
    municipio.value = ''
  }
})

watch(
  () => props.catalogos,
  (cat) => {
    if (cat && !categoria.value && cat.categorias.length) {
      categoria.value = cat.categorias[0]!.nombrecategoria
      consultar()
    }
  },
  { immediate: true },
)

const columnas: Columna[] = [
  { clave: 'nombreestado', titulo: 'Estado' },
  { clave: 'nombremunicipio', titulo: 'Municipio' },
  { clave: 'nombreruta', titulo: 'Ruta' },
  { clave: 'tiporuta', titulo: 'Tipo' },
  { clave: 'niveldificultad', titulo: 'Dificultad' },
  { clave: 'mejorhorarioinicio', titulo: 'Horario inicio' },
  { clave: 'duracionestimada', titulo: 'Duración (min)', tipo: 'numero' },
  { clave: 'distanciatotalmetros', titulo: 'Distancia (m)', tipo: 'numero' },
  { clave: 'costobaseparadas', titulo: 'Costo paradas', tipo: 'dinero' },
  { clave: 'totaletapas', titulo: 'Etapas', tipo: 'numero' },
  { clave: 'categorias', titulo: 'Categorías' },
  { clave: 'curadorocreador', titulo: 'Curador / Creador' },
]

const totalFijas = computed(() => filas.value.filter((f) => f.tiporuta === 'fija').length)
const totalDinamicas = computed(() => filas.value.filter((f) => f.tiporuta === 'dinámica').length)
const duracionPromedio = computed(() => {
  if (!filas.value.length) return 0
  return filas.value.reduce((a, f) => a + Number(f.duracionestimada ?? 0), 0) / filas.value.length
})

async function consultar() {
  if (!categoria.value) {
    avisar('Selecciona una categoría para ejecutar CON-02.', 'info')
    return
  }
  cargando.value = true
  try {
    const params: Record<string, string> = { categoria: categoria.value }
    if (estado.value) params.estado = estado.value
    if (municipio.value) params.municipio = municipio.value
    filas.value = (await http.get('/b/consultas/con-02', { params })).data
    consultado.value = true
  } catch (e) {
    avisar(mensajeError(e), 'error')
    filas.value = []
  } finally {
    cargando.value = false
  }
}

function limpiar() {
  estado.value = ''
  municipio.value = ''
  if (props.catalogos?.categorias.length) {
    categoria.value = props.catalogos.categorias[0]!.nombrecategoria
    consultar()
  }
}

function claveDe(f: Fila): RutaClave {
  return {
    estado: String(f.nombreestado ?? ''),
    municipio: String(f.nombremunicipio ?? ''),
    ruta: String(f.nombreruta ?? ''),
  }
}

onMounted(() => {
  if (categoria.value && !consultado.value) consultar()
})
</script>

<template>
  <div class="pila">
    <section class="tarjeta">
      <div class="tarjeta-cab">
        <div>
          <h2><span class="pastilla-rep">CON-02</span> Rutas por categoría y territorio (M-10)</h2>
          <small>Consulta rutas clasificadas bajo una categoría temática en un estado o municipio, con duración estimada derivada (RE-26).</small>
        </div>
      </div>

      <form class="filtros-grid" @submit.prevent="consultar">
        <div class="campo">
          <label>Categoría <span class="req">*</span></label>
          <select v-model="categoria" required>
            <option value="" disabled>Selecciona una categoría…</option>
            <option v-for="c in catalogos?.categorias ?? []" :key="c.nombrecategoria" :value="c.nombrecategoria">
              {{ c.nombrecategoria }}
            </option>
          </select>
        </div>

        <div class="campo">
          <label>Estado (opcional)</label>
          <select v-model="estado">
            <option value="">Todos los estados</option>
            <option v-for="e in catalogos?.estados ?? []" :key="e" :value="e">{{ e }}</option>
          </select>
        </div>

        <div class="campo">
          <label>Municipio (opcional)</label>
          <select v-model="municipio">
            <option value="">Todos los municipios</option>
            <option v-for="m in municipiosFiltrados" :key="`${m.nombreestado}|${m.nombremunicipio}`" :value="m.nombremunicipio">
              {{ m.nombremunicipio }}{{ !estado ? ` (${m.nombreestado})` : '' }}
            </option>
          </select>
        </div>

        <div class="fila botones">
          <button type="submit" class="boton" :disabled="cargando || !categoria">
            <Icono nombre="buscar" :tam="15" />{{ cargando ? 'Consultando…' : 'Consultar' }}
          </button>
          <button type="button" class="boton secundario" :disabled="cargando" @click="limpiar">Limpiar</button>
        </div>
      </form>
    </section>

    <section v-if="consultado" class="kpis">
      <Kpi icono="ruta" tono="azul" :valor="numero(filas.length)" etiqueta="Rutas encontradas" />
      <Kpi icono="escudo" tono="verde" :valor="numero(totalFijas)" etiqueta="Rutas fijas" />
      <Kpi icono="perfil" tono="morado" :valor="numero(totalDinamicas)" etiqueta="Rutas dinámicas visibles" />
      <Kpi icono="reloj" tono="naranja" :valor="duracionTexto(duracionPromedio)" etiqueta="Duración promedio" />
    </section>

    <section class="tarjeta">
      <p v-if="cargando" class="cargando">Ejecutando consulta CON-02…</p>
      <TablaDatos v-else :filas="filas" :columnas="columnas" :titulo="`CON-02_${categoria || 'rutas'}`">
        <template #acciones="{ fila }">
          <div class="fila acc">
            <button type="button" class="boton secundario peq-btn" title="Abrir calculadora (VA-B-02)"
                    @click="emit('abrirCalculadora', claveDe(fila))">
              <Icono nombre="reloj" :tam="13" />Calcular
            </button>
            <button type="button" class="boton secundario peq-btn" title="Servicios en esta ruta (CON-03)"
                    @click="emit('abrirServicios', claveDe(fila))">
              <Icono nombre="servicios" :tam="13" />Servicios
            </button>
            <button type="button" class="boton secundario peq-btn" title="Paradas y vías (CON-06)"
                    @click="emit('abrirParadas', claveDe(fila))">
              <Icono nombre="bus" :tam="13" />Paradas
            </button>
          </div>
        </template>
      </TablaDatos>
    </section>
  </div>
</template>

<style scoped>
.filtros-grid { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)) auto; gap: 12px; align-items: end; }
.botones { justify-content: flex-end; }
.acc { gap: 5px; flex-wrap: nowrap; }
.peq-btn { padding: 5px 8px; font-size: 11.5px; }
@media (max-width: 980px) { .filtros-grid { grid-template-columns: 1fr 1fr; } .botones { grid-column: 1 / -1; } }
@media (max-width: 620px) { .filtros-grid { grid-template-columns: 1fr; } }
</style>
