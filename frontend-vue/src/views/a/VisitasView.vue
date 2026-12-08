<script setup lang="ts">
// Módulo A · M-31 · Check-in de visita por cercanía (VA-A-02) e historial de visitas (REQ-A-09).
// Con la latitud, longitud y elevación del teléfono lista los hitos a menos de un radio (50 m por
// defecto) y separa los de un mismo edificio por la diferencia de altura. La visita habilita
// evaluar el hito (RR-A-09) · Autoría: Stephany Trias
import { computed, onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { numero } from '@/lib/formato'
import type { Columna } from '@/config/reportes'
import TablaDatos from '@/components/TablaDatos.vue'
import Icono from '@/components/Icono.vue'
import Kpi from '@/components/Kpi.vue'

type Fila = Record<string, any>
const visitas = ref<Fila[]>([])
const hitos = ref<Fila[]>([])
const hitoSel = ref('')
const enviando = ref(false)

const columnas: Columna[] = [
  { clave: 'hito', titulo: 'Hito' }, { clave: 'parroquia', titulo: 'Parroquia' }, { clave: 'municipio', titulo: 'Municipio' },
  { clave: 'estado', titulo: 'Estado' }, { clave: 'fechahora', titulo: 'Fecha y hora', tipo: 'fechahora' },
]
const claveHito = (h: Fila) => [h.estado, h.municipio, h.parroquia, h.hito].join('|')

async function cargar() {
  try {
    const [v, c] = await Promise.all([http.get('/a/mis-visitas'), http.get('/a/catalogos')])
    visitas.value = v.data
    hitos.value = c.data.hitos
  } catch (e) { avisar(mensajeError(e), 'error') }
}
onMounted(cargar)

async function registrar() {
  if (!hitoSel.value) return
  const [estado, municipio, parroquia, hito] = hitoSel.value.split('|')
  await registrarHito({ estado, municipio, parroquia, hito })
  hitoSel.value = ''
}
async function registrarHito(h: Fila) {
  enviando.value = true
  try {
    avisar((await http.post('/a/visitas', { estado: h.estado, municipio: h.municipio, parroquia: h.parroquia, hito: h.hito })).data.mensaje)
    await cargar()
  } catch (e) { avisar(mensajeError(e), 'error') } finally { enviando.value = false }
}

// ---------------- VA-A-02 · check-in por cercanía
const pos = reactive({ latitud: null as number | null, longitud: null as number | null, elevacion: null as number | null, radio: 50 })
const origen = ref('')          // 'gps' o el nombre del hito simulado
const simulado = ref('')
const cercanos = ref<Fila[] | null>(null)
const buscando = ref(false)
const TOLERANCIA_PISO = 3      // metros de diferencia de altura para considerar «tu mismo nivel»

function usarGps() {
  if (!('geolocation' in navigator)) { avisar('Este navegador no da la ubicación. Usa «Simular que estoy en…».', 'error'); return }
  buscando.value = true
  navigator.geolocation.getCurrentPosition(async (p) => {
    pos.latitud = Number(p.coords.latitude.toFixed(6))
    pos.longitud = Number(p.coords.longitude.toFixed(6))
    pos.elevacion = p.coords.altitude != null ? Number(p.coords.altitude.toFixed(1)) : (pos.elevacion ?? 0)
    origen.value = 'gps'
    await buscarCercanos()
  }, (err) => {
    buscando.value = false
    avisar(err.code === 1 ? 'No diste permiso de ubicación. Puedes usar «Simular que estoy en…».' : 'No se pudo obtener la ubicación. Usa «Simular que estoy en…».', 'error')
  }, { enableHighAccuracy: true, timeout: 10000 })
}
async function simular() {
  const h = hitos.value.find((x) => claveHito(x) === simulado.value)
  if (!h) return
  pos.latitud = Number(h.latitud); pos.longitud = Number(h.longitud)
  pos.elevacion = Number(h.elevacion) + Number(h.alturaenestructura ?? 0)
  origen.value = h.hito
  await buscarCercanos()
}
async function buscarCercanos() {
  if (pos.latitud == null || pos.longitud == null) return
  buscando.value = true
  try {
    cercanos.value = (await http.get('/a/hitos-cercanos', { params: { latitud: pos.latitud, longitud: pos.longitud, elevacion: pos.elevacion ?? 0, radio: pos.radio } })).data
  } catch (e) { avisar(mensajeError(e), 'error') } finally { buscando.value = false }
}
const mismoNivel = (c: Fila) => Math.abs(Number(c.diferenciaalturam)) <= TOLERANCIA_PISO
const hayCercanos = computed(() => (cercanos.value?.length ?? 0) > 0)
</script>

<template>
  <div class="pila">
    <div class="kpis">
      <Kpi icono="visita" tono="azul" :valor="numero(visitas.length)" etiqueta="Visitas registradas" />
      <Kpi icono="hito" tono="verde" :valor="numero(new Set(visitas.map((v) => v.hito)).size)" etiqueta="Hitos distintos" />
    </div>
    <section class="tarjeta">
      <h2>Check-in por cercanía</h2>
      <small class="sub">VA-A-02 · con la ubicación del teléfono busca los hitos a menos del radio. La diferencia de altura separa los hitos de un mismo edificio (por ejemplo, dos pisos de un museo).</small>
      <div class="fila inicio">
        <button class="boton" :disabled="buscando" @click="usarGps"><Icono nombre="ubicacion" :tam="15" />Usar mi ubicación</button>
        <span class="tenue">o</span>
        <div class="campo crece"><label>Simular que estoy en… (para probar en la computadora)</label>
          <select v-model="simulado" @change="simular"><option value="" disabled>Elige un hito</option><option v-for="h in hitos" :key="claveHito(h)" :value="claveHito(h)">{{ h.hito }} · {{ h.municipio }}, {{ h.estado }}</option></select></div>
        <div class="campo radio"><label>Radio (m)</label><input v-model.number="pos.radio" type="number" min="5" max="5000" step="5" @change="buscarCercanos" /></div>
      </div>
      <p v-if="pos.latitud != null" class="tenue mt">
        <Icono nombre="ubicacion" :tam="13" /> {{ origen === 'gps' ? 'Tu ubicación' : `Simulando: ${origen}` }} · lat {{ pos.latitud }} · lon {{ pos.longitud }} · elevación {{ pos.elevacion }} m</p>
      <template v-if="cercanos">
        <div v-if="hayCercanos" class="cercanos mt">
          <div v-for="c in cercanos" :key="claveHito(c)" class="cercano" :class="{ otro: !mismoNivel(c) }">
            <div class="dato">
              <b>{{ c.hito }}</b>
              <small>{{ c.parroquia }}, {{ c.municipio }}</small>
              <small>
                <span class="chip" :class="Number(c.distanciam) <= 10 ? 'verde' : 'cielo'">a {{ c.distanciam }} m</span>
                <span class="chip" :class="mismoNivel(c) ? 'verde' : 'naranja'">{{ mismoNivel(c) ? 'tu mismo nivel' : `${Number(c.diferenciaalturam) > 0 ? '+' : ''}${c.diferenciaalturam} m · otro piso` }}</span>
                <span v-if="c.estadooperativo !== 'disponible'" class="chip rojo">{{ c.estadooperativo }}</span>
              </small>
            </div>
            <button class="boton mini" :disabled="enviando || c.estadooperativo !== 'disponible'" :title="c.estadooperativo !== 'disponible' ? 'El hito no está disponible' : ''" @click="registrarHito(c)">
              <Icono nombre="check" :tam="13" />Registrar visita</button>
          </div>
        </div>
        <p v-else class="aviso info mt"><Icono nombre="info" :tam="15" /><span>No hay hitos a menos de {{ pos.radio }} m de este punto. Acércate a uno o aumenta el radio.</span></p>
      </template>
    </section>

    <section class="tarjeta">
      <h2>Registrar una visita de la lista</h2>
      <small class="sub">La base rechaza la visita si el hito está cerrado o fuera de su horario (reglas del módulo A).</small>
      <div class="fila inicio">
        <div class="campo crece"><label>Hito</label>
          <select v-model="hitoSel"><option value="" disabled>Elige un hito</option><option v-for="h in hitos" :key="claveHito(h)" :value="claveHito(h)">{{ h.hito }} · {{ h.municipio }}, {{ h.estado }}</option></select></div>
        <button class="boton" :disabled="!hitoSel || enviando" @click="registrar"><Icono nombre="check" :tam="15" />Registrar</button>
      </div>
    </section>
    <section class="tarjeta">
      <h2>Historial de visitas</h2>
      <TablaDatos :filas="visitas" :columnas="columnas" />
    </section>
  </div>
</template>

<style scoped>
.kpis { display: grid; grid-template-columns: repeat(auto-fit, minmax(190px, 1fr)); gap: 12px; }
.inicio { gap: 12px; align-items: flex-end; margin-top: 12px; }
.crece { flex: 1; min-width: 240px; }
.inicio { flex-wrap: wrap; }
.radio { width: 110px; }
.mt { margin-top: 12px; }
.cercanos { display: grid; gap: 8px; }
.cercano { display: flex; align-items: center; gap: 12px; padding: 10px 12px; border: 1px solid var(--borde, #e3e6ea); border-radius: 10px; }
.cercano.otro { opacity: .78; border-style: dashed; }
.cercano .dato { flex: 1; display: flex; flex-direction: column; gap: 3px; }
.cercano .dato small { display: flex; gap: 6px; flex-wrap: wrap; align-items: center; }
</style>
