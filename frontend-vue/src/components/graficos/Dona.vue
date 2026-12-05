<script setup lang="ts">
// Gráfico de dona con leyenda y porcentajes · Autoría: Nadibeth Buiz
import { computed, ref } from 'vue'

const props = withDefaults(defineProps<{ items: { etiqueta: string; valor: number; color: string }[]; centro?: string; subcentro?: string }>(), {})
const total = computed(() => props.items.reduce((s, i) => s + i.valor, 0) || 1)
const R = 52, C = 2 * Math.PI * R
const arcos = computed(() => {
  let acum = 0
  return props.items.map((it) => {
    const largo = (it.valor / total.value) * C
    const a = { ...it, largo: Math.max(0, largo - 2), desplazo: -acum, pct: (it.valor / total.value) * 100 }
    acum += largo
    return a
  })
})
const encima = ref<string | null>(null)
</script>

<template>
  <div class="dona">
    <svg viewBox="0 0 140 140" role="img" :aria-label="'Distribución: ' + items.map((i) => i.etiqueta).join(', ')">
      <circle cx="70" cy="70" :r="R" fill="none" stroke="#eef1f6" stroke-width="18" />
      <circle v-for="a in arcos" :key="a.etiqueta" cx="70" cy="70" :r="R" fill="none" :stroke="a.color" stroke-width="18"
              :stroke-dasharray="`${a.largo} ${C}`" :stroke-dashoffset="a.desplazo" transform="rotate(-90 70 70)"
              :opacity="encima && encima !== a.etiqueta ? .4 : 1" @mouseenter="encima = a.etiqueta" @mouseleave="encima = null">
        <title>{{ a.etiqueta }}: {{ a.valor.toLocaleString('es-VE') }} ({{ a.pct.toFixed(1) }} %)</title>
      </circle>
      <text x="70" y="70" text-anchor="middle" class="c1">{{ centro }}</text>
      <text x="70" y="85" text-anchor="middle" class="c2">{{ subcentro }}</text>
    </svg>
    <ul>
      <li v-for="a in arcos" :key="a.etiqueta" @mouseenter="encima = a.etiqueta" @mouseleave="encima = null">
        <i :style="{ background: a.color }" />{{ a.etiqueta }}<b>{{ a.pct.toFixed(1).replace('.', ',') }} %</b>
      </li>
    </ul>
  </div>
</template>

<style scoped>
.dona { display: flex; align-items: center; gap: 18px; }
svg { width: 140px; flex-shrink: 0; }
circle { transition: opacity .12s; }
.c1 { font-size: 17px; font-weight: 800; fill: var(--texto); }
.c2 { font-size: 9px; fill: var(--tenue); }
ul { list-style: none; margin: 0; padding: 0; flex: 1; display: flex; flex-direction: column; gap: 7px; font-size: 12px; }
li { display: flex; align-items: center; gap: 8px; color: var(--texto-2); text-transform: capitalize; }
li i { width: 9px; height: 9px; border-radius: 50%; }
li b { margin-left: auto; font-variant-numeric: tabular-nums; color: var(--texto); }
</style>
