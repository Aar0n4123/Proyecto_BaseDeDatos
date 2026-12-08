<script setup lang="ts">
// Despachador de reportes: REP-C (M-15 a M-19, Nadibeth Buiz) y REP-B (M-47 a M-50, Aaron Rojas)
// Los reportes del módulo A muestran el marcador hasta que su autora los entregue.
import { computed, defineAsyncComponent } from 'vue'
import { useRoute } from 'vue-router'
import { buscarReporte } from '@/config/reportes'
import Icono from '@/components/Icono.vue'

const PANTALLAS: Record<string, ReturnType<typeof defineAsyncComponent>> = {
  'rep-a-01': defineAsyncComponent(() => import('./reportes/RepA01.vue')),
  'rep-a-02': defineAsyncComponent(() => import('./reportes/RepA02.vue')),
  'rep-a-03': defineAsyncComponent(() => import('./reportes/RepA03.vue')),
  'rep-a-04': defineAsyncComponent(() => import('./reportes/RepA04.vue')),
  'rep-a-05': defineAsyncComponent(() => import('./reportes/RepA05.vue')),  'rep-b-01': defineAsyncComponent(() => import('./reportes/RepB01.vue')),
  'rep-b-02': defineAsyncComponent(() => import('./reportes/RepB02.vue')),
  'rep-b-03': defineAsyncComponent(() => import('./reportes/RepB03.vue')),
  'rep-b-04': defineAsyncComponent(() => import('./reportes/RepB04.vue')),
  'rep-c-01': defineAsyncComponent(() => import('./reportes/RepC01.vue')),
  'rep-c-02': defineAsyncComponent(() => import('./reportes/RepC02.vue')),
  'rep-c-03': defineAsyncComponent(() => import('./reportes/RepC03.vue')),
  'rep-c-04': defineAsyncComponent(() => import('./reportes/RepC04.vue')),
  'rep-c-05': defineAsyncComponent(() => import('./reportes/RepC05.vue')),
}
const route = useRoute()
const codigo = computed(() => String(route.params.codigo))
const reporte = computed(() => buscarReporte(codigo.value))
</script>

<template>
  <component :is="PANTALLAS[codigo]" v-if="PANTALLAS[codigo]" :key="codigo" />
  <section v-else class="tarjeta marcador">
    <Icono nombre="reportes" :tam="26" />
    <h2>{{ reporte?.titulo }}</h2>
    <p class="tenue">Reporte del módulo {{ reporte?.modulo }} a cargo de {{ reporte?.autor }}; aún no se ha entregado.</p>
  </section>
</template>

<style scoped>
.marcador { max-width: 560px; margin: 40px auto; text-align: center; display: flex; flex-direction: column; align-items: center; gap: 10px; padding: 30px; }
</style>
