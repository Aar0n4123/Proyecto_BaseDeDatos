<script setup lang="ts">
// Módulo A · Mis visitas (REQ-A-09): registrar el paso por un hito; habilita evaluarlo
// (RR-A-09) · Autoría: Stephany Trias
import { onMounted, ref } from 'vue'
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
  enviando.value = true
  try { avisar((await http.post('/a/visitas', { estado, municipio, parroquia, hito })).data.mensaje); hitoSel.value = ''; await cargar() }
  catch (e) { avisar(mensajeError(e), 'error') } finally { enviando.value = false }
}
</script>

<template>
  <div class="pila">
    <div class="kpis">
      <Kpi icono="visita" tono="azul" :valor="numero(visitas.length)" etiqueta="Visitas registradas" />
      <Kpi icono="hito" tono="verde" :valor="numero(new Set(visitas.map((v) => v.hito)).size)" etiqueta="Hitos distintos" />
    </div>
    <section class="tarjeta">
      <h2>Registrar una visita</h2>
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
.crece { flex: 1; }
</style>
