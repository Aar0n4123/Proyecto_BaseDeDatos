<script setup lang="ts">
// Barras horizontales con etiqueta a la izquierda y valor a la derecha · Autoría: Nadibeth Buiz
import { computed } from 'vue'

const props = withDefaults(defineProps<{
  items: { etiqueta: string; valor: number; detalle?: string }[]; color?: string; formato?: (n: number) => string; anchoEtiqueta?: number
}>(), { color: '#1e3a8a', anchoEtiqueta: 120 })

const max = computed(() => Math.max(1, ...props.items.map((i) => i.valor)))
const fmt = (n: number) => (props.formato ? props.formato(n) : n.toLocaleString('es-VE'))
</script>

<template>
  <div class="barras">
    <div v-for="it in items" :key="it.etiqueta" class="fila-b" :title="`${it.etiqueta}: ${fmt(it.valor)}${it.detalle ? ' · ' + it.detalle : ''}`">
      <span class="etq-b" :style="{ width: anchoEtiqueta + 'px' }">{{ it.etiqueta }}</span>
      <span class="pista-b"><span class="barra-b" :style="{ width: Math.max(2, (it.valor / max) * 100) + '%', background: color }" /></span>
      <b class="val-b">{{ fmt(it.valor) }}</b>
    </div>
    <p v-if="!items.length" class="vacio">Sin datos para graficar.</p>
  </div>
</template>

<style scoped>
.barras { display: flex; flex-direction: column; gap: 9px; }
.fila-b { display: flex; align-items: center; gap: 10px; font-size: 12px; }
.etq-b { color: var(--texto-2); flex-shrink: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.pista-b { flex: 1; height: 10px; }
.barra-b { display: block; height: 100%; border-radius: 0 4px 4px 0; transition: width .4s ease; }
.fila-b:hover .barra-b { filter: brightness(1.15); }
.val-b { min-width: 38px; text-align: right; font-variant-numeric: tabular-nums; font-size: 12px; }
</style>
