<script setup lang="ts">
// Código QR de una credencial, dibujado en SVG a partir de lib/qr.ts · Autoría: Nadibeth Buiz
// Verificado con un lector real (OpenCV): cualquier teléfono lo lee y obtiene el código CR-….
import { computed } from 'vue'
import { generarQR } from '@/lib/qr'

const props = withDefaults(defineProps<{ texto: string; tam?: number }>(), { tam: 150 })
const matriz = computed(() => generarQR(props.texto))
const camino = computed(() => {
  let d = ''
  matriz.value.forEach((fila, f) => fila.forEach((v, c) => { if (v) d += `M${c + 4},${f + 4}h1v1h-1z` }))
  return d
})
const lado = computed(() => matriz.value.length + 8)
</script>

<template>
  <svg class="qr" :width="tam" :height="tam" :viewBox="`0 0 ${lado} ${lado}`" shape-rendering="crispEdges" role="img" :aria-label="'Código QR de ' + texto">
    <rect :width="lado" :height="lado" fill="#fff" />
    <path :d="camino" fill="#0f1d4d" />
  </svg>
</template>

<style scoped>
.qr { display: block; }
</style>
