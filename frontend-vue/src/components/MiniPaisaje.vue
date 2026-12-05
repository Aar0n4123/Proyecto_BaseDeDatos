<script setup lang="ts">
// Miniatura ilustrada (montañas al atardecer) para fichas y experiencias, sin fotos externas · Autoría: Nadibeth Buiz
import { computed } from 'vue'

const props = withDefaults(defineProps<{ variante?: number }>(), { variante: 0 })
const PALETAS = [
  ['#7fb4e6', '#ffd3a1', '#3b4f8f', '#2a7a5a'], ['#f6a96b', '#ffe3b5', '#6b3f7a', '#3f6f4f'], ['#5aa0d8', '#c8e6ff', '#2f5d8a', '#2e7d4f'],
  ['#28305e', '#f08a5d', '#3a2a55', '#1d3a2c'], ['#8ec5d6', '#fdf0d0', '#4a6fa5', '#5c8a3a'],
]
const p = computed(() => PALETAS[Math.abs(props.variante) % PALETAS.length]!)
</script>

<template>
  <svg viewBox="0 0 64 50" preserveAspectRatio="xMidYMid slice" aria-hidden="true">
    <rect width="64" height="50" :fill="p[0]" />
    <circle cx="46" cy="16" r="6" :fill="p[1]" />
    <path d="M0 50V34l14-14 10 9 12-15 14 13 14-6v29z" :fill="p[2]" />
    <path d="M0 50V40l12-5 12 4 14-6 12 5 14-3v15z" :fill="p[3]" />
  </svg>
</template>

<style scoped>
svg { display: block; overflow: hidden; }
</style>
