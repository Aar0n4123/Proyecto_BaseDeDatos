<script setup lang="ts">
// M-17 · REP-C-03 Desempeño de guías · Autoría: Nadibeth Buiz
// Fuente: v_rep_c03_desempeno_guias (una fila por guía, todo el histórico). Rol: institución, guía y visitante.
import { computed, onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { buscarReporte } from '@/config/reportes'
import { capital, numero } from '@/lib/formato'
import ReporteMarco from '@/components/ReporteMarco.vue'
import Kpi from '@/components/Kpi.vue'
import Icono from '@/components/Icono.vue'
import BarrasHorizontales from '@/components/graficos/BarrasHorizontales.vue'
import { PRIMARIO } from '@/components/graficos/paleta'

type Fila = Record<string, any>
const reporte = buscarReporte('rep-c-03')!
const datos = ref<Fila[]>([])
const borrador = reactive({ estado: '', idioma: '', especialidad: '' })
const aplicado = reactive({ ...borrador })
const generando = ref(false)

async function generar(primera = false) {
  generando.value = true
  try {
    if (primera) datos.value = (await http.get('/c/reportes/rep-c-03')).data
    Object.assign(aplicado, borrador)
  } catch (e) { avisar(mensajeError(e), 'error') } finally { generando.value = false }
}
onMounted(() => generar(true))

const partes = (s: unknown, sep = ',') => String(s ?? '').split(sep).map((x) => x.trim()).filter(Boolean)
const estadoDe = (f: Fila) => partes(f.zona).at(-1) ?? ''
const estados = computed(() => [...new Set(datos.value.map(estadoDe))].sort())
const idiomas = computed(() => [...new Set(datos.value.flatMap((f) => partes(f.idiomas)))].sort())
const especialidades = computed(() => [...new Set(datos.value.flatMap((f) => partes(f.especialidades)))].sort())
const filas = computed(() => datos.value.filter((f) => (!aplicado.estado || estadoDe(f) === aplicado.estado)
  && (!aplicado.idioma || partes(f.idiomas).includes(aplicado.idioma)) && (!aplicado.especialidad || partes(f.especialidades).includes(aplicado.especialidad)))
  .sort((a, b) => Number(b.experienciastotales) - Number(a.experienciastotales) || Number(b.calificacionpromedio ?? 0) - Number(a.calificacionpromedio ?? 0)))
const suma = (k: string) => filas.value.reduce((s, f) => s + Number(f[k] ?? 0), 0)
const promedio = (k: string) => { const v = filas.value.filter((f) => f[k] != null); return v.length ? v.reduce((s, f) => s + Number(f[k]), 0) / v.length : 0 }
const top = computed(() => filas.value.slice(0, 5).map((f) => ({ etiqueta: `${f.nombres.split(' ')[0]} ${f.apellidos.split(' ')[0]}`, valor: Number(f.experienciastotales) })))
const coma = (n: number, d = 1) => n.toFixed(d).replace('.', ',')
const salida = computed(() => filas.value.map((f) => [`${f.nombres} ${f.apellidos}`, f.numerortn, f.idiomas, f.especialidades, f.zona, partes(f.rutasadscritas, '·').length, f.experienciastotales, f.experienciasvigentes, f.calificacionpromedio ?? '', f.seguridadpromedio ?? '']))
</script>

<template>
  <ReporteMarco :reporte="reporte" fuente="v_rep_c03_desempeno_guias" :generando="generando" @generar="generar()"
                :filtros="{ Estado: aplicado.estado, Período: 'histórico completo', Idioma: aplicado.idioma, Especialidad: aplicado.especialidad }"
                :columnas="['Guía', 'RTN', 'Idiomas', 'Especialidades', 'Zona', 'Rutas', 'Experiencias', 'Vigentes', 'Calificación', 'Seguridad']" :filas="salida">
    <template #filtros>
      <div class="campo"><label>Estado</label><select v-model="borrador.estado"><option value="">Todos</option><option v-for="e in estados" :key="e">{{ e }}</option></select></div>
      <div class="campo"><label>Período</label><select disabled><option>Histórico completo</option></select></div>
      <div class="campo"><label>Idioma</label><select v-model="borrador.idioma"><option value="">Todos</option><option v-for="i in idiomas" :key="i" :value="i">{{ capital(i) }}</option></select></div>
      <div class="campo"><label>Especialidad</label><select v-model="borrador.especialidad"><option value="">Todas</option><option v-for="e in especialidades" :key="e">{{ e }}</option></select></div>
    </template>
    <template #kpis>
      <Kpi icono="guias" tono="azul" :valor="numero(filas.length)" etiqueta="Guías activos" />
      <Kpi icono="experiencia" tono="naranja" :valor="numero(suma('experienciastotales'))" etiqueta="Experiencias" :chip="`${suma('experienciasvigentes')} vigentes`" />
      <Kpi icono="estrella" tono="oro" :valor="coma(promedio('calificacionpromedio'))" etiqueta="Calificación de sus rutas" />
      <Kpi icono="escudo" tono="verde" :valor="coma(promedio('seguridadpromedio'))" etiqueta="Índice de seguridad promedio" />
    </template>
    <template #grafico>
      <section class="tarjeta">
        <h2>Experiencias dirigidas</h2>
        <small class="sub">Top 5 de guías{{ aplicado.estado ? ` en ${aplicado.estado}` : '' }}, histórico.</small>
        <BarrasHorizontales class="mt" :items="top" :color="PRIMARIO" :ancho-etiqueta="110" />
        <p class="aviso info peq mt"><Icono nombre="escudo" :tam="15" /><span>El índice de seguridad y la calificación salen de las evaluaciones de las rutas a las que cada guía está adscrito.</span></p>
      </section>
    </template>
    <template #tabla>
      <h2>Datos de salida · desempeño por guía</h2>
      <small class="sub">Guía identificado por RTN + licencia; idiomas y especialidades multivaluados.</small>
      <div class="tabla-marco mt">
        <table class="tabla">
          <thead><tr><th>Guía · idiomas · especialidades</th><th>Zona</th><th class="num">Rutas</th><th class="num">Exp. (vig.)</th><th class="num">Calif.</th><th class="num">Seg.</th></tr></thead>
          <tbody>
            <tr v-for="f in filas" :key="f.numerortn">
              <td><strong>{{ f.nombres }} {{ f.apellidos }}</strong><div class="mini tenue mono">{{ f.numerortn }} · {{ f.codigolicencia }}</div>
                <div class="mini tenue">{{ partes(f.idiomas).map(capital).join(', ') }} · {{ f.especialidades }}</div></td>
              <td class="peq">{{ partes(f.zona)[0] }}</td>
              <td class="num">{{ partes(f.rutasadscritas, '·').length }}</td>
              <td class="num">{{ f.experienciastotales }} ({{ f.experienciasvigentes }})</td>
              <td class="num">{{ f.calificacionpromedio != null ? coma(Number(f.calificacionpromedio)) : '—' }}</td>
              <td class="num">{{ f.seguridadpromedio != null ? coma(Number(f.seguridadpromedio)) : '—' }}</td>
            </tr>
            <tr v-if="!filas.length"><td colspan="6" class="vacio">Sin guías para esos filtros.</td></tr>
          </tbody>
        </table>
      </div>
    </template>
  </ReporteMarco>
</template>

<style scoped>
.mt { margin-top: 12px; }
</style>
