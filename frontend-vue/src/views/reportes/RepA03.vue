<script setup lang="ts">
// REP-A-03 Afluencia de visitas por hito · Autoría: Stephany Trias
import ReporteA from './ReporteA.vue'
</script>

<template>
  <ReporteA codigo="rep-a-03" fuente="v_rep_a03_afluencia_visitas" barra-etiqueta="hito" barra-valor="totalvisitas" titulo-grafico="Hitos más visitados"
            :indicadores="[{ etiqueta: 'Filas hito-mes', icono: 'hito', tono: 'azul', clave: '', modo: 'filas' }, { etiqueta: 'Visitas', icono: 'visita', tono: 'naranja', clave: 'totalvisitas', modo: 'suma' }, { etiqueta: 'Visitantes únicos', icono: 'usuarios', tono: 'verde', clave: 'visitantesunicos', modo: 'suma' }]" />
</template>
