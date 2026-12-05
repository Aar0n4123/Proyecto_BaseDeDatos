<script setup lang="ts">
// Tarjeta de indicador: ícono en cuadro de color, cifra grande, etiqueta y variación opcional · Autoría: Nadibeth Buiz
import Icono from './Icono.vue'

withDefaults(defineProps<{ icono: string; valor: string | number; etiqueta: string; tono?: string; chip?: string; chipTono?: string }>(),
  { tono: 'azul', chipTono: 'verde' })
</script>

<template>
  <div class="kpi tarjeta">
    <span class="ico" :class="tono"><Icono :nombre="icono" :tam="18" /></span>
    <div class="txt">
      <strong>{{ valor }}</strong>
      <small>{{ etiqueta }}</small>
    </div>
    <span v-if="chip" class="chip" :class="chipTono">{{ chip }}</span>
  </div>
</template>

<style scoped>
.kpi { display: flex; align-items: center; gap: 12px; padding: 14px 16px; }
.ico { width: 38px; height: 38px; border-radius: 10px; display: grid; place-items: center; flex-shrink: 0; }
.ico.azul { background: var(--primario-suave); color: var(--primario); }
.ico.verde { background: var(--verde-suave); color: var(--verde); }
.ico.naranja { background: var(--naranja-suave); color: var(--naranja); }
.ico.rojo { background: var(--rojo-suave); color: var(--rojo); }
.ico.morado { background: var(--morado-suave); color: var(--morado); }
.ico.oro { background: var(--oro-suave); color: #a16c00; }
.ico.cielo { background: var(--cielo-suave); color: var(--cielo); }
.txt { display: flex; flex-direction: column; min-width: 0; }
.txt strong { font-size: 21px; font-weight: 800; letter-spacing: -.01em; line-height: 1.15; font-variant-numeric: tabular-nums; }
.txt small { color: var(--tenue); font-size: 12px; }
.chip { margin-left: auto; align-self: center; }
</style>
