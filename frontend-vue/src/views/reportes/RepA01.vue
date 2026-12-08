<script setup lang="ts">
// REP-A-01 Estado de conservación de hitos por territorio · Autoría: Stephany Trias
import ReporteA from './ReporteA.vue'
</script>

<template>
  <ReporteA codigo="rep-a-01" fuente="v_rep_a01_conservacion_hitos" barra-etiqueta="categoria" barra-valor="totalhitos" titulo-grafico="Hitos por categoría"
            :indicadores="[{ etiqueta: 'Hitos', icono: 'hito', tono: 'azul', clave: 'totalhitos', modo: 'suma' }, { etiqueta: 'Disponibles', icono: 'check', tono: 'verde', clave: 'disponibles', modo: 'suma' }, { etiqueta: 'En restauración', icono: 'editar', tono: 'naranja', clave: 'enrestauracion', modo: 'suma' }, { etiqueta: '% operativo promedio', icono: 'porcentaje', tono: 'oro', clave: 'porcentajeoperativo', modo: 'promedio' }]" />
</template>
