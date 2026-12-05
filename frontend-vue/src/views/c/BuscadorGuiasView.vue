<script setup lang="ts">
// M-04 · VA-C-02 · Buscador de guías por idioma, especialidad y zona · Autoría: Nadibeth Buiz
import { onMounted, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import TablaDatos from '@/components/TablaDatos.vue'

type Fila = Record<string, unknown>
const rutas = ref<Fila[]>([])
const rutaElegida = ref('')
const idioma = ref('español')
const especialidad = ref('')
const resultado = ref<Fila[] | null>(null)
const error = ref('')

onMounted(async () => {
  try {
    rutas.value = (await http.get('/c/rutas')).data
  } catch (e) {
    error.value = mensajeError(e)
  }
})

async function buscar() {
  const r = rutas.value[Number(rutaElegida.value)]
  if (!r) return
  error.value = ''
  try {
    resultado.value = (await http.get('/c/guias/buscar', {
      params: { estado: r.nombreestado, municipio: r.nombremunicipio, ruta: r.nombreruta, idioma: idioma.value, especialidad: especialidad.value },
    })).data
  } catch (e) {
    error.value = mensajeError(e)
  }
}
</script>

<template>
  <section>
    <h1>Buscar guías</h1>
    <p class="tenue">VA-C-02 · Guías adscritos a la ruta o asignados a su municipio; primero los que hablan tu idioma.</p>
    <form class="tarjeta fila-form" @submit.prevent="buscar">
      <select v-model="rutaElegida" required style="min-width: 320px">
        <option value="" disabled>Ruta…</option>
        <option v-for="(r, i) in rutas" :key="i" :value="String(i)">{{ r.nombreruta }} ({{ r.nombreestado }})</option>
      </select>
      <select v-model="idioma">
        <option v-for="l in ['español', 'inglés', 'francés', 'italiano', 'portugués', 'alemán', 'neerlandés']" :key="l">{{ l }}</option>
      </select>
      <input v-model="especialidad" placeholder="Especialidad (opcional), p. ej. historia" />
      <button class="boton">Buscar</button>
    </form>
    <p v-if="error" class="alerta error">{{ error }}</p>
    <TablaDatos v-if="resultado" :filas="resultado" titulo="Guías" :resaltar="(f) => !!f.hablasuidioma" :columnas="[
      { clave: 'posicion', titulo: '#', tipo: 'numero' }, { clave: 'guia', titulo: 'Guía' },
      { clave: 'hablasuidioma', titulo: 'Habla tu idioma', tipo: 'logico' }, { clave: 'idiomas', titulo: 'Idiomas' },
      { clave: 'especialidades', titulo: 'Especialidades' }, { clave: 'aniostrayectoria', titulo: 'Años', tipo: 'numero' },
      { clave: 'tarifahoraria', titulo: 'Tarifa/hora', tipo: 'dinero' }, { clave: 'vinculo', titulo: 'Vínculo' }]" />
  </section>
</template>

<style scoped>
.fila-form { display: flex; gap: 10px; flex-wrap: wrap; padding: 14px; margin: 12px 0; }
</style>
