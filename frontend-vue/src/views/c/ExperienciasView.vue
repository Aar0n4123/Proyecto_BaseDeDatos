<script setup lang="ts">
// REQ-C-07 y CON-07 (b) · Experiencias promocionales · Autoría: Nadibeth Buiz
// Arriba: ¿qué experiencias vigentes aplican a una ruta? Abajo: el catálogo completo.
import { computed, onMounted, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import TablaDatos from '@/components/TablaDatos.vue'

type Fila = Record<string, unknown>
const rutas = ref<Fila[]>([])
const rutaElegida = ref('')
const aplican = ref<Fila[] | null>(null)
const todas = ref<Fila[]>([])
const soloVigentes = ref(true)
const error = ref('')

const catalogo = computed(() => (soloVigentes.value ? todas.value.filter((x) => x.estadovigencia === 'vigente') : todas.value))

onMounted(async () => {
  try {
    rutas.value = (await http.get('/c/rutas')).data
    todas.value = (await http.get('/c/vistas/experiencias')).data
  } catch (e) {
    error.value = mensajeError(e)
  }
})

async function buscar() {
  const r = rutas.value[Number(rutaElegida.value)]
  if (!r) return
  try {
    aplican.value = (await http.get('/c/experiencias-vigentes', {
      params: { estado: r.nombreestado, municipio: r.nombremunicipio, ruta: r.nombreruta },
    })).data
  } catch (e) {
    error.value = mensajeError(e)
  }
}
</script>

<template>
  <section>
    <h1>Experiencias promocionales</h1>
    <p v-if="error" class="alerta error">{{ error }}</p>

    <div class="tarjeta bloque">
      <h2>¿Qué experiencias vigentes aplican a un recorrido? <small class="tenue">CON-07</small></h2>
      <div class="fila-form">
        <select v-model="rutaElegida" @change="buscar" style="min-width: 380px">
          <option value="" disabled>Elige una ruta…</option>
          <option v-for="(r, i) in rutas" :key="i" :value="String(i)">{{ r.nombreruta }} — {{ r.nombremunicipio }}, {{ r.nombreestado }}</option>
        </select>
      </div>
      <template v-if="aplican">
        <p v-if="!aplican.length" class="tenue">No hay experiencias vigentes hoy para esa ruta.</p>
        <ul v-else>
          <li v-for="(x, i) in aplican" :key="i">
            <strong>{{ x.titulo }}</strong> con {{ x.guia }}<span v-if="x.comerciopromotor"> y {{ x.comerciopromotor }}</span>:
            {{ Number(x.preciocondescuento).toLocaleString('es-VE', { style: 'currency', currency: 'USD' }) }}
            ({{ x.porcentajedescuento }} % de descuento)<span v-if="x.codigopromocional"> · código <code>{{ x.codigopromocional }}</code></span>
            <br /><small class="tenue">Incluye: {{ [x.hitosincluidos, x.serviciosincluidos].filter(Boolean).join(' · ') }}</small>
          </li>
        </ul>
      </template>
    </div>

    <h2>Catálogo <label class="tenue" style="font-size: 14px; font-weight: normal"><input type="checkbox" v-model="soloVigentes" /> solo vigentes hoy</label></h2>
    <TablaDatos :filas="catalogo" titulo="Experiencias" :columnas="[
      { clave: 'titulo', titulo: 'Título' }, { clave: 'estadovigencia', titulo: 'Vigencia' },
      { clave: 'nombreruta', titulo: 'Ruta' }, { clave: 'guia', titulo: 'Guía' }, { clave: 'comerciopromotor', titulo: 'Comercio' },
      { clave: 'preciototal', titulo: 'Precio', tipo: 'dinero' }, { clave: 'porcentajedescuento', titulo: 'Descuento', tipo: 'porcentaje' },
      { clave: 'preciocondescuento', titulo: 'Precio final', tipo: 'dinero' }, { clave: 'cupomaximo', titulo: 'Cupo', tipo: 'numero' },
      { clave: 'fechavencimiento', titulo: 'Vence', tipo: 'fecha' }, { clave: 'diasrestantes', titulo: 'Días restantes', tipo: 'numero' },
      { clave: 'codigopromocional', titulo: 'Código' }]" />
  </section>
</template>

<style scoped>
.bloque { padding: 16px 20px; margin: 12px 0 20px; }
.fila-form { display: flex; gap: 10px; flex-wrap: wrap; margin: 8px 0; }
ul { margin: 8px 0 0 18px; }
li { margin-bottom: 8px; }
</style>
