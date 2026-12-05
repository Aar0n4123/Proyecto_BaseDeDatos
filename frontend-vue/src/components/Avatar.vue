<script setup lang="ts">
// Avatar con iniciales y color estable por nombre · Autoría: Nadibeth Buiz
import { computed } from 'vue'
import { iniciales, colorDe } from '@/lib/formato'

const props = withDefaults(defineProps<{ nombre?: string | null; tam?: number; color?: string }>(), { tam: 34 })
const estilo = computed(() => ({
  width: props.tam + 'px', height: props.tam + 'px', fontSize: Math.round(props.tam * 0.38) + 'px',
  background: props.color ?? colorDe(props.nombre),
}))
</script>

<template>
  <span class="avatar" :style="estilo" :title="nombre ?? ''">{{ iniciales(nombre) }}</span>
</template>

<style scoped>
.avatar { display: inline-grid; place-items: center; border-radius: 50%; color: #fff; font-weight: 700; flex-shrink: 0; letter-spacing: .02em; }
</style>
