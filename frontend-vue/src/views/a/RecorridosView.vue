<script setup lang="ts">
// Módulo A · Mis recorridos (REQ-A-08): iniciar una ruta y terminarla como completada o
// abandonada. RR-A-08 y la seguridad por fila los valida la base · Autoría: Stephany Trias
import { computed, onMounted, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { numero } from '@/lib/formato'
import type { Columna } from '@/config/reportes'
import TablaDatos from '@/components/TablaDatos.vue'
import Icono from '@/components/Icono.vue'
import Kpi from '@/components/Kpi.vue'

type Fila = Record<string, any>
const recorridos = ref<Fila[]>([])
const rutas = ref<Fila[]>([])
const rutaSel = ref('')
const enviando = ref(false)

const columnas: Columna[] = [
  { clave: 'ruta', titulo: 'Ruta' }, { clave: 'municipio', titulo: 'Municipio' }, { clave: 'estado', titulo: 'Estado' },
  { clave: 'inicio', titulo: 'Inicio', tipo: 'fechahora' }, { clave: 'fin', titulo: 'Fin', tipo: 'fechahora' },
  { clave: 'minutos', titulo: 'Duración (min)', tipo: 'numero' }, { clave: 'estatus', titulo: 'Estatus' },
]
const claveRuta = (r: Fila) => [r.estado, r.municipio, r.ruta].join('|')

async function cargar() {
  try {
    const [r, c] = await Promise.all([http.get('/a/mis-recorridos'), http.get('/a/catalogos')])
    recorridos.value = r.data
    rutas.value = c.data.rutas
  } catch (e) { avisar(mensajeError(e), 'error') }
}
onMounted(cargar)
const cuenta = (s: string) => recorridos.value.filter((r) => r.estatus === s).length
const enCurso = computed(() => recorridos.value.filter((r) => r.estatus === 'en curso'))

async function iniciar() {
  if (!rutaSel.value) return
  const [estado, municipio, ruta] = rutaSel.value.split('|')
  enviando.value = true
  try { avisar((await http.post('/a/recorridos', { estado, municipio, ruta })).data.mensaje); rutaSel.value = ''; await cargar() }
  catch (e) { avisar(mensajeError(e), 'error') } finally { enviando.value = false }
}
async function terminar(r: Fila, estatus: 'completado' | 'abandonado') {
  try { avisar((await http.put('/a/recorridos/terminar', { inicio: r.inicio, estatus })).data.mensaje); await cargar() }
  catch (e) { avisar(mensajeError(e), 'error') }
}
</script>

<template>
  <div class="pila">
    <div class="kpis">
      <Kpi icono="recorrido" tono="azul" :valor="numero(recorridos.length)" etiqueta="Recorridos" />
      <Kpi icono="reloj" tono="naranja" :valor="numero(cuenta('en curso'))" etiqueta="En curso" />
      <Kpi icono="check" tono="verde" :valor="numero(cuenta('completado'))" etiqueta="Completados" />
      <Kpi icono="x" tono="oro" :valor="numero(cuenta('abandonado'))" etiqueta="Abandonados" />
    </div>
    <section class="tarjeta">
      <h2>Iniciar un recorrido</h2>
      <small class="sub">Al completarlo podrás evaluar la ruta (RR-A-09: solo se evalúa lo que se recorrió).</small>
      <div class="fila inicio">
        <div class="campo crece"><label>Ruta</label>
          <select v-model="rutaSel"><option value="" disabled>Elige una ruta</option><option v-for="r in rutas" :key="claveRuta(r)" :value="claveRuta(r)">{{ r.ruta }} · {{ r.municipio }}, {{ r.estado }}</option></select></div>
        <button class="boton" :disabled="!rutaSel || enviando" @click="iniciar"><Icono nombre="recorrido" :tam="15" />Iniciar</button>
      </div>
      <div v-for="r in enCurso" :key="r.inicio" class="aviso info en-curso">
        <Icono nombre="reloj" :tam="15" /><span>En curso: <b>{{ r.ruta }}</b></span>
        <button class="boton mini" @click="terminar(r, 'completado')">Completar</button>
        <button class="boton secundario mini" @click="terminar(r, 'abandonado')">Abandonar</button>
      </div>
    </section>
    <section class="tarjeta">
      <h2>Historial de recorridos</h2>
      <TablaDatos :filas="recorridos" :columnas="columnas" />
    </section>
  </div>
</template>

<style scoped>
.kpis { display: grid; grid-template-columns: repeat(auto-fit, minmax(190px, 1fr)); gap: 12px; }
.inicio { gap: 12px; align-items: flex-end; margin-top: 12px; }
.crece { flex: 1; }
.en-curso { margin-top: 10px; display: flex; align-items: center; gap: 10px; }
.en-curso span { flex: 1; }
</style>
