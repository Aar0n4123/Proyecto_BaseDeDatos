<script setup lang="ts">
// Ventana modal sencilla (Esc o clic fuera para cerrar) · Autoría: Nadibeth Buiz
import { onMounted, onBeforeUnmount } from 'vue'
import Icono from './Icono.vue'

withDefaults(defineProps<{ titulo: string; subtitulo?: string; ancho?: number }>(), { ancho: 560 })
const emit = defineEmits<{ cerrar: [] }>()
const tecla = (e: KeyboardEvent) => { if (e.key === 'Escape') emit('cerrar') }
onMounted(() => window.addEventListener('keydown', tecla))
onBeforeUnmount(() => window.removeEventListener('keydown', tecla))
</script>

<template>
  <Teleport to="body">
    <div class="velo" @mousedown.self="emit('cerrar')">
      <section class="modal" :style="{ maxWidth: ancho + 'px' }" role="dialog" aria-modal="true" :aria-label="titulo">
        <header>
          <div>
            <h2>{{ titulo }}</h2>
            <small v-if="subtitulo">{{ subtitulo }}</small>
          </div>
          <button class="boton texto icono" aria-label="Cerrar" @click="emit('cerrar')"><Icono nombre="x" /></button>
        </header>
        <div class="cuerpo"><slot /></div>
        <footer v-if="$slots.pie"><slot name="pie" /></footer>
      </section>
    </div>
  </Teleport>
</template>

<style scoped>
.velo { position: fixed; inset: 0; background: rgba(10, 20, 56, .45); display: grid; place-items: center; padding: 20px; z-index: 50; animation: aparecer .15s ease; }
.modal { width: 100%; background: #fff; border-radius: 14px; box-shadow: var(--sombra-alta); max-height: calc(100vh - 40px); display: flex; flex-direction: column; }
header { display: flex; justify-content: space-between; align-items: flex-start; padding: 16px 18px 10px; }
header small { color: var(--tenue); font-size: 12px; }
.cuerpo { padding: 6px 18px 16px; overflow-y: auto; }
footer { display: flex; justify-content: flex-end; gap: 8px; padding: 12px 18px; border-top: 1px solid var(--borde); }
@keyframes aparecer { from { opacity: 0; } }
</style>
