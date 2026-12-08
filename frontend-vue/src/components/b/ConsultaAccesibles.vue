<script setup lang="ts">
// M-46 · VA-B-03 · Búsqueda avanzada de rutas por equipamiento de paradas y accesibilidad vial · Autoría: Aaron Rojas
import { onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { numero } from '@/lib/formato'
import type { Columna } from '@/config/reportes'
import type { CatalogosB, Fila, RutaClave } from '@/lib/moduloB'
import TablaDatos from '@/components/TablaDatos.vue'
import Kpi from '@/components/Kpi.vue'
import Icono from '@/components/Icono.vue'

defineProps<{ catalogos: CatalogosB | null }>()
const emit = defineEmits<{
  abrirCalculadora: [clave: RutaClave]
  abrirParadas: [clave: RutaClave]
}>()

const filtros = reactive({
  estado: '',
  dificultad: '',
  modoPermitido: '',
  nivelAccesibilidad: '',
  soloTrazadoAccesible: false,
  sinCierresTotales: true,
  techo: false,
  iluminacion: false,
  taquilla: false,
  vigilancia: false,
  estacionamiento: false,
  bicicletero: false,
})

const filas = ref<Fila[]>([])
const cargando = ref(false)
const consultado = ref(false)

const columnas: Columna[] = [
  { clave: 'nombreestado', titulo: 'Estado' },
  { clave: 'nombremunicipio', titulo: 'Municipio' },
  { clave: 'nombreruta', titulo: 'Ruta' },
  { clave: 'tiporuta', titulo: 'Tipo' },
  { clave: 'niveldificultad', titulo: 'Dificultad' },
  { clave: 'duracionestimada', titulo: 'Duración (min)', tipo: 'numero' },
  { clave: 'distanciatotalmetros', titulo: 'Distancia (m)', tipo: 'numero' },
  { clave: 'costobaseparadas', titulo: 'Costo base', tipo: 'dinero' },
  { clave: 'trazadosruta', titulo: 'Trazados viales' },
  { clave: 'modosentodoslostramos', titulo: 'Modos en todos los tramos' },
  { clave: 'paradascompatibles', titulo: 'Paradas compat.', tipo: 'numero' },
  { clave: 'detalleparadascompatibles', titulo: 'Paradas activas compatibles' },
]

async function buscar() {
  cargando.value = true
  try {
    const params: Record<string, string | boolean> = {
      soloTrazadoAccesible: filtros.soloTrazadoAccesible,
      sinCierresTotales: filtros.sinCierresTotales,
      techo: filtros.techo,
      iluminacion: filtros.iluminacion,
      taquilla: filtros.taquilla,
      vigilancia: filtros.vigilancia,
      estacionamiento: filtros.estacionamiento,
      bicicletero: filtros.bicicletero,
    }
    if (filtros.estado) params.estado = filtros.estado
    if (filtros.dificultad) params.dificultad = filtros.dificultad
    if (filtros.modoPermitido) params.modoPermitido = filtros.modoPermitido
    if (filtros.nivelAccesibilidad) params.nivelAccesibilidad = filtros.nivelAccesibilidad

    filas.value = (await http.get('/b/rutas/accesibles', { params })).data
    consultado.value = true
  } catch (e) {
    avisar(mensajeError(e), 'error')
    filas.value = []
  } finally {
    cargando.value = false
  }
}

function presetAccesibleTotal() {
  filtros.modoPermitido = 'vehículo adaptado'
  filtros.soloTrazadoAccesible = true
  filtros.sinCierresTotales = true
  filtros.nivelAccesibilidad = 'alta'
  buscar()
}

function limpiar() {
  filtros.estado = ''
  filtros.dificultad = ''
  filtros.modoPermitido = ''
  filtros.nivelAccesibilidad = ''
  filtros.soloTrazadoAccesible = false
  filtros.sinCierresTotales = false
  filtros.techo = false
  filtros.iluminacion = false
  filtros.taquilla = false
  filtros.vigilancia = false
  filtros.estacionamiento = false
  filtros.bicicletero = false
  buscar()
}

function claveDe(f: Fila): RutaClave {
  return {
    estado: String(f.nombreestado ?? ''),
    municipio: String(f.nombremunicipio ?? ''),
    ruta: String(f.nombreruta ?? ''),
  }
}

onMounted(buscar)
</script>

<template>
  <div class="pila">
    <section class="tarjeta">
      <div class="tarjeta-cab">
        <div>
          <h2><span class="pastilla-rep">VA-B-03</span> Buscador avanzado por accesibilidad y equipamiento (M-46)</h2>
          <small>Combina trazado vial accesible (a nivel/rampa), ausencia de cierres totales, modo permitido en el 100 % de los tramos y equipamiento de paradas activas.</small>
        </div>
        <button type="button" class="boton secundario peq-btn" @click="presetAccesibleTotal">
          <Icono nombre="accesible" :tam="14" />Filtro movilidad reducida
        </button>
      </div>

      <form class="pila" @submit.prevent="buscar">
        <div class="fila-campos">
          <div class="campo">
            <label>Estado</label>
            <select v-model="filtros.estado">
              <option value="">Todos los estados</option>
              <option v-for="e in catalogos?.estados ?? []" :key="e" :value="e">{{ e }}</option>
            </select>
          </div>

          <div class="campo">
            <label>Nivel de dificultad</label>
            <select v-model="filtros.dificultad">
              <option value="">Cualquiera</option>
              <option v-for="d in catalogos?.dificultadesRuta ?? ['baja', 'media', 'alta']" :key="d" :value="d">{{ d }}</option>
            </select>
          </div>

          <div class="campo">
            <label>Modo permitido (en todos los tramos)</label>
            <select v-model="filtros.modoPermitido">
              <option value="">Cualquier modo</option>
              <option v-for="m in catalogos?.modosTransporte ?? []" :key="m" :value="m">{{ m }}</option>
            </select>
          </div>

          <div class="campo">
            <label>Accesibilidad mínima en paradas</label>
            <select v-model="filtros.nivelAccesibilidad">
              <option value="">Cualquier nivel</option>
              <option value="alta">Alta (estricta)</option>
              <option value="media">Media o superior</option>
              <option value="baja">Baja o superior</option>
            </select>
          </div>
        </div>

        <div class="bloques-checks">
          <div class="grupo">
            <span class="etq">Condiciones de red vial</span>
            <div class="fila envolver">
              <label class="casilla"><input v-model="filtros.soloTrazadoAccesible" type="checkbox" />Solo trazado accesible (a nivel / rampa)</label>
              <label class="casilla"><input v-model="filtros.sinCierresTotales" type="checkbox" />Sin tramos en cierre total</label>
            </div>
          </div>

          <div class="grupo">
            <span class="etq">Equipamiento requerido en paradas activas</span>
            <div class="fila envolver">
              <label class="casilla"><input v-model="filtros.techo" type="checkbox" />Techo</label>
              <label class="casilla"><input v-model="filtros.iluminacion" type="checkbox" />Iluminación</label>
              <label class="casilla"><input v-model="filtros.taquilla" type="checkbox" />Taquilla</label>
              <label class="casilla"><input v-model="filtros.vigilancia" type="checkbox" />Vigilancia</label>
              <label class="casilla"><input v-model="filtros.estacionamiento" type="checkbox" />Estacionamiento</label>
              <label class="casilla"><input v-model="filtros.bicicletero" type="checkbox" />Bicicletero</label>
            </div>
          </div>
        </div>

        <div class="fila derecha">
          <button type="button" class="boton secundario" :disabled="cargando" @click="limpiar">Limpiar</button>
          <button type="submit" class="boton" :disabled="cargando">
            <Icono nombre="filtro" :tam="15" />{{ cargando ? 'Buscando…' : 'Aplicar criterios' }}
          </button>
        </div>
      </form>
    </section>

    <section v-if="consultado" class="kpis">
      <Kpi icono="accesible" tono="verde" :valor="numero(filas.length)" etiqueta="Rutas compatibles" />
      <Kpi icono="bus" tono="azul" :valor="numero(filas.reduce((a, f) => a + Number(f.paradascompatibles ?? 0), 0))" etiqueta="Paradas activas compatibles" />
    </section>

    <section class="tarjeta">
      <p v-if="cargando" class="cargando">Buscando rutas compatibles en PostgreSQL…</p>
      <TablaDatos v-else :filas="filas" :columnas="columnas" titulo="VA-B-03_rutas_accesibles">
        <template #acciones="{ fila }">
          <div class="fila acc">
            <button type="button" class="boton secundario peq-btn" @click="emit('abrirCalculadora', claveDe(fila))">
              <Icono nombre="reloj" :tam="13" />Calcular
            </button>
            <button type="button" class="boton secundario peq-btn" @click="emit('abrirParadas', claveDe(fila))">
              <Icono nombre="bus" :tam="13" />Paradas
            </button>
          </div>
        </template>
      </TablaDatos>
    </section>
  </div>
</template>

<style scoped>
.bloques-checks { display: grid; grid-template-columns: 1fr 1.4fr; gap: 14px; padding: 12px; background: #f8f9fc; border: 1px solid var(--borde); border-radius: 10px; }
.grupo { display: flex; flex-direction: column; gap: 8px; }
.acc { gap: 5px; }
.peq-btn { padding: 5px 8px; font-size: 11.5px; }
@media (max-width: 900px) { .bloques-checks { grid-template-columns: 1fr; } }
</style>
