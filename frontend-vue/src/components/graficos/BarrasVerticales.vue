<script setup lang="ts">
// Barras verticales (simples o apiladas) con valor total encima y tooltip al pasar el ratón · Autoría: Nadibeth Buiz
import { computed, ref } from 'vue'

export interface Serie { nombre: string; color: string; valores: number[] }
const props = withDefaults(defineProps<{
  categorias: string[]; series: Serie[]; alto?: number; totales?: boolean; resaltar?: number | null
  colorResaltado?: string; formato?: (n: number) => string; leyenda?: boolean
}>(), { alto: 220, totales: true, resaltar: null, colorResaltado: '#1e3a8a', leyenda: true })

const fmt = (n: number) => (props.formato ? props.formato(n) : n.toLocaleString('es-VE'))
const ANCHO = 520
const M = { arriba: 22, abajo: 26, izq: 34, der: 6 }
const alto = computed(() => props.alto)
const total = (i: number) => props.series.reduce((s, x) => s + (x.valores[i] ?? 0), 0)
const maximo = computed(() => {
  const m = Math.max(1, ...props.categorias.map((_, i) => total(i)))
  const paso = Math.pow(10, Math.floor(Math.log10(m)))
  return Math.ceil(m / paso) * paso
})
const marcas = computed(() => [0, 0.25, 0.5, 0.75, 1].map((f) => Math.round(maximo.value * f)))
const zona = computed(() => ({ w: ANCHO - M.izq - M.der, h: alto.value - M.arriba - M.abajo }))
const paso = computed(() => zona.value.w / Math.max(1, props.categorias.length))
const anchoBarra = computed(() => Math.min(34, paso.value * 0.62))
const y = (v: number) => M.arriba + zona.value.h - (v / maximo.value) * zona.value.h

const segmentos = computed(() => props.categorias.map((cat, i) => {
  let acumulado = 0
  const x = M.izq + paso.value * i + (paso.value - anchoBarra.value) / 2
  const visibles = props.series.filter((s) => (s.valores[i] ?? 0) > 0)
  return {
    cat, i, x,
    partes: visibles.map((s, k) => {
      const v = s.valores[i] ?? 0
      const y0 = y(acumulado), y1 = y(acumulado + v)
      acumulado += v
      const color = props.resaltar === i && props.series.length === 1 ? props.colorResaltado : s.color
      // 2 px de separación entre segmentos apilados; el de arriba lleva las esquinas redondeadas
      return { nombre: s.nombre, v, color, yy: y1, hh: Math.max(0, y0 - y1 - (k > 0 ? 2 : 0)), tope: k === visibles.length - 1 }
    }),
  }
}))

const encima = ref<number | null>(null)
const tooltip = computed(() => {
  if (encima.value === null) return null
  const i = encima.value
  return { titulo: props.categorias[i], filas: props.series.map((s) => ({ nombre: s.nombre, color: s.color, v: s.valores[i] ?? 0 })), total: total(i),
           izq: ((M.izq + paso.value * (i + 0.5)) / ANCHO) * 100 }
})
</script>

<template>
  <div class="grafico">
    <div v-if="leyenda && series.length > 1" class="leyenda">
      <span v-for="s in series" :key="s.nombre"><i :style="{ background: s.color }" />{{ s.nombre }}</span>
    </div>
    <div class="lienzo">
      <svg :viewBox="`0 0 ${ANCHO} ${alto}`" role="img" :aria-label="`Gráfico de barras: ${categorias.join(', ')}`">
        <g class="rejilla">
          <g v-for="m in marcas" :key="m">
            <line :x1="M.izq" :x2="ANCHO - M.der" :y1="y(m)" :y2="y(m)" />
            <text :x="M.izq - 6" :y="y(m) + 3.5" text-anchor="end">{{ m.toLocaleString('es-VE') }}</text>
          </g>
        </g>
        <g v-for="b in segmentos" :key="b.cat" @mouseenter="encima = b.i" @mouseleave="encima = null">
          <rect class="zona-hover" :x="M.izq + paso * b.i" :y="M.arriba" :width="paso" :height="zona.h" />
          <path v-for="(p, k) in b.partes" :key="k" :fill="p.color" :opacity="encima !== null && encima !== b.i ? .55 : 1"
                :d="p.tope && p.hh > 4
                  ? `M${b.x},${p.yy + p.hh} V${p.yy + 4} q0,-4 4,-4 h${anchoBarra - 8} q4,0 4,4 V${p.yy + p.hh} Z`
                  : `M${b.x},${p.yy} h${anchoBarra} v${p.hh} h${-anchoBarra} Z`" />
          <text v-if="totales && total(b.i) > 0" class="total" :x="b.x + anchoBarra / 2" :y="y(total(b.i)) - 5" text-anchor="middle">{{ fmt(total(b.i)) }}</text>
          <text class="cat" :x="b.x + anchoBarra / 2" :y="alto - 8" text-anchor="middle">{{ b.cat }}</text>
        </g>
        <line class="base" :x1="M.izq" :x2="ANCHO - M.der" :y1="y(0)" :y2="y(0)" />
      </svg>
      <div v-if="tooltip" class="tooltip" :style="{ left: tooltip.izq + '%' }">
        <strong>{{ tooltip.titulo }}</strong>
        <div v-for="f in tooltip.filas" :key="f.nombre" class="tt-fila"><i :style="{ background: f.color }" />{{ f.nombre }}<b>{{ fmt(f.v) }}</b></div>
        <div v-if="tooltip.filas.length > 1" class="tt-fila total-tt">Total<b>{{ fmt(tooltip.total) }}</b></div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.grafico { width: 100%; }
.leyenda { display: flex; gap: 14px; flex-wrap: wrap; font-size: 11.5px; color: var(--texto-2); margin-bottom: 6px; }
.leyenda span { display: inline-flex; align-items: center; gap: 6px; }
.leyenda i { width: 9px; height: 9px; border-radius: 2px; display: inline-block; }
.lienzo { position: relative; }
svg { width: 100%; height: auto; display: block; overflow: visible; }
.rejilla line { stroke: #edf0f5; stroke-width: 1; }
.rejilla text, .cat { fill: var(--tenue); font-size: 10px; }
.base { stroke: #c9cfdb; stroke-width: 1; }
.total { fill: var(--texto); font-size: 10.5px; font-weight: 700; }
.zona-hover { fill: transparent; }
path { transition: opacity .12s; }
.tooltip { position: absolute; top: 0; transform: translateX(-50%); background: #0f1d4d; color: #fff; padding: 8px 10px; border-radius: 8px;
  font-size: 11.5px; pointer-events: none; min-width: 130px; box-shadow: var(--sombra-alta); z-index: 2; }
.tt-fila { display: flex; align-items: center; gap: 6px; margin-top: 3px; }
.tt-fila i { width: 8px; height: 8px; border-radius: 2px; }
.tt-fila b { margin-left: auto; padding-left: 10px; }
.total-tt { border-top: 1px solid rgba(255,255,255,.2); padding-top: 3px; }
</style>
