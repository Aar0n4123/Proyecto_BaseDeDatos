<script setup lang="ts">
// REP-A-02 Hitos y rutas mejor y peor evaluados · Autoría: Stephany Trias
import ReporteA from './ReporteA.vue'
</script>

<template>
  <ReporteA codigo="rep-a-02" fuente="v_rep_a02_ranking_evaluaciones" barra-etiqueta="nombreelemento" barra-valor="calificacionpromedio" titulo-grafico="Mejor calificados"
            :indicadores="[{ etiqueta: 'Elementos evaluados', icono: 'estrella', tono: 'azul', clave: '', modo: 'filas' }, { etiqueta: 'Evaluaciones', icono: 'documento', tono: 'naranja', clave: 'totalevaluaciones', modo: 'suma' }, { etiqueta: 'Calificación promedio', icono: 'estrella', tono: 'oro', clave: 'calificacionpromedio', modo: 'promedio' }, { etiqueta: 'Seguridad promedio', icono: 'escudo', tono: 'verde', clave: 'seguridadpromedio', modo: 'promedio' }]" />
</template>
