<script setup lang="ts">
// REP-A-04 Eventos culturales por región y mes · Autoría: Stephany Trias
import ReporteA from './ReporteA.vue'
</script>

<template>
  <ReporteA codigo="rep-a-04" fuente="v_rep_a04_eventos_region_mes" barra-etiqueta="municipio" barra-valor="totaleventos" titulo-grafico="Municipios con más eventos"
            :indicadores="[{ etiqueta: 'Filas región-mes', icono: 'calendario', tono: 'azul', clave: '', modo: 'filas' }, { etiqueta: 'Eventos', icono: 'eventos', tono: 'naranja', clave: 'totaleventos', modo: 'suma' }, { etiqueta: 'Hitos sede', icono: 'hito', tono: 'verde', clave: 'hitossedeinvolucrados', modo: 'suma' }]" />
</template>
