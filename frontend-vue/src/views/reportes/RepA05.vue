<script setup lang="ts">
// REP-A-05 Recorridos completados y abandonados por ruta · Autoría: Stephany Trias
import ReporteA from './ReporteA.vue'
</script>

<template>
  <ReporteA codigo="rep-a-05" fuente="v_rep_a05_recorridos_rutas" barra-etiqueta="nombreruta" barra-valor="totalrecorridos" titulo-grafico="Rutas más recorridas"
            :indicadores="[{ etiqueta: 'Recorridos', icono: 'recorrido', tono: 'azul', clave: 'totalrecorridos', modo: 'suma' }, { etiqueta: 'Completados', icono: 'check', tono: 'verde', clave: 'completados', modo: 'suma' }, { etiqueta: 'Abandonados', icono: 'x', tono: 'naranja', clave: 'abandonados', modo: 'suma' }, { etiqueta: '% completados promedio', icono: 'porcentaje', tono: 'oro', clave: 'porcentajecompletados', modo: 'promedio' }]" />
</template>
