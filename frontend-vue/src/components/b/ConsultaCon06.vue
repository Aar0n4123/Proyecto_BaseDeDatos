<script setup lang="ts">
// M-14 · CON-06 · Paradas a lo largo de una ruta y estado operativo de vías adyacentes · Autoría: Aaron Rojas
import { computed, ref, watch } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { numero } from '@/lib/formato'
import type { Columna } from '@/config/reportes'
import { claveRuta, parseClaveRuta, type Fila, type RutaClave, type RutaResumen } from '@/lib/moduloB'
import TablaDatos from '@/components/TablaDatos.vue'
import Kpi from '@/components/Kpi.vue'
import Icono from '@/components/Icono.vue'

const props = defineProps<{
  rutas: RutaResumen[]
  rutaInicial?: RutaClave | null
}>()

const rutaSel = ref('')
const incluirAdyacentes = ref(true)
const filas = ref<Fila[]>([])
const cargando = ref(false)
const consultado = ref(false)

const columnas: Columna[] = [
  { clave: 'ordenetapa', titulo: 'Etapa', tipo: 'numero' },
  { clave: 'vinculoruta', titulo: 'Vínculo' },
  { clave: 'codigoparada', titulo: 'Cód. parada' },
  { clave: 'nombreparada', titulo: 'Parada' },
  { clave: 'modalidad', titulo: 'Modalidad' },
  { clave: 'estadooperativoparada', titulo: 'Estado parada' },
  { clave: 'disponibletransbordo', titulo: 'Transbordo', tipo: 'logico' },
  { clave: 'nivelaccesibilidad', titulo: 'Accesib.' },
  { clave: 'tarifabasica', titulo: 'Tarifa', tipo: 'dinero' },
  { clave: 'codigovia', titulo: 'Vía' },
  { clave: 'nombrevia', titulo: 'Nombre vía' },
  { clave: 'numerotramo', titulo: 'Tramo', tipo: 'numero' },
  { clave: 'estadooperativotramo', titulo: 'Estado tramo' },
  { clave: 'incidenciasactivastramo', titulo: 'Inc. activas', tipo: 'numero' },
  { clave: 'tramooperativosinincidencias', titulo: 'Tramo OK', tipo: 'logico' },
  { clave: 'todasviasparadaoperativas', titulo: 'Vías OK', tipo: 'logico' },
  { clave: 'detalleincidenciasactivas', titulo: 'Detalle incidencias activas' },
]

watch(
  () => props.rutaInicial,
  (ini) => {
    if (ini) {
      rutaSel.value = `${ini.estado}|${ini.municipio}|${ini.ruta}`
      consultar()
    }
  },
  { immediate: true },
)

watch(
  () => props.rutas,
  (lista) => {
    if (!rutaSel.value && lista.length) {
      rutaSel.value = claveRuta(lista[0]!)
      consultar()
    }
  },
  { immediate: true },
)

const paradasUnicas = computed(() => {
  const mapa = new Map<string, Fila>()
  for (const f of filas.value) {
    const cod = String(f.codigoparada ?? '')
    if (cod && !mapa.has(cod)) mapa.set(cod, f)
  }
  return Array.from(mapa.values())
})

const disponiblesTransbordo = computed(() => paradasUnicas.value.filter((p) => Boolean(p.disponibletransbordo)).length)
const paradasTodasOk = computed(() => paradasUnicas.value.filter((p) => Boolean(p.todasviasparadaoperativas)).length)
const tramosConAlerta = computed(() => filas.value.filter((f) => !f.tramooperativosinincidencias).length)

const tieneAlerta = (f: Fila) => !f.disponibletransbordo || !f.tramooperativosinincidencias

async function consultar() {
  const clave = parseClaveRuta(rutaSel.value)
  if (!clave) return
  cargando.value = true
  try {
    filas.value = (
      await http.get('/b/consultas/con-06', {
        params: {
          estado: clave.estado,
          municipio: clave.municipio,
          ruta: clave.ruta,
          incluirAdyacentes: incluirAdyacentes.value,
        },
      })
    ).data
    consultado.value = true
  } catch (e) {
    avisar(mensajeError(e), 'error')
    filas.value = []
  } finally {
    cargando.value = false
  }
}
</script>

<template>
  <div class="pila">
    <section class="tarjeta">
      <div class="tarjeta-cab">
        <div>
          <h2><span class="pastilla-rep">CON-06</span> Paradas y estado vial adyacente de una ruta (M-14)</h2>
          <small>Verifica si las paradas de la ruta y sus vías adyacentes están operativas, disponibles para transbordo (RE-24) y libres de incidencias activas.</small>
        </div>
      </div>

      <form class="filtros-grid" @submit.prevent="consultar">
        <div class="campo">
          <label>Ruta <span class="req">*</span></label>
          <select v-model="rutaSel" required @change="consultar">
            <option value="" disabled>Selecciona una ruta…</option>
            <option v-for="r in rutas" :key="claveRuta(r)" :value="claveRuta(r)">
              {{ r.nombreruta }} · {{ r.nombremunicipio }}, {{ r.nombreestado }} ({{ r.tiporuta }})
            </option>
          </select>
        </div>

        <label class="interruptor chk-ady">
          <input v-model="incluirAdyacentes" type="checkbox" @change="consultar" />
          <span class="pista" />
          Incluir paradas en tramos transitados y cercanas a hitos
        </label>

        <button type="submit" class="boton" :disabled="cargando || !rutaSel">
          <Icono nombre="buscar" :tam="15" />{{ cargando ? 'Consultando…' : 'Verificar estado vial' }}
        </button>
      </form>
    </section>

    <section v-if="consultado" class="kpis">
      <Kpi icono="bus" tono="azul" :valor="numero(paradasUnicas.length)" etiqueta="Paradas vinculadas" />
      <Kpi icono="check" tono="verde" :valor="numero(disponiblesTransbordo)" etiqueta="Con transbordo disponible" />
      <Kpi icono="tramo" tono="cielo" :valor="numero(paradasTodasOk)" etiqueta="Con todas sus vías OK" />
      <Kpi icono="incidencia" :tono="tramosConAlerta > 0 ? 'rojo' : 'verde'" :valor="numero(tramosConAlerta)" etiqueta="Tramos con cierre o incidencia" />
    </section>

    <p v-if="consultado && tramosConAlerta > 0" class="aviso alerta">
      <Icono nombre="incidencia" :tam="16" />
      <span>Las filas resaltadas en ámbar indican paradas sin transbordo disponible o vías adyacentes con cierre parcial/total o incidencias activas.</span>
    </p>

    <section class="tarjeta">
      <p v-if="cargando" class="cargando">Verificando paradas y estado operativo de vías adyacentes…</p>
      <TablaDatos v-else :filas="filas" :columnas="columnas" :resaltar="tieneAlerta" titulo="CON-06_paradas_y_estado_vial" />
    </section>
  </div>
</template>

<style scoped>
.filtros-grid { display: grid; grid-template-columns: minmax(260px, 1.4fr) auto auto; gap: 14px; align-items: end; }
.chk-ady { padding-bottom: 8px; }
@media (max-width: 980px) { .filtros-grid { grid-template-columns: 1fr; } .chk-ady { padding-bottom: 0; } }
</style>
