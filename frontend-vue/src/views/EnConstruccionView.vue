<script setup lang="ts">
// Marcador para las pantallas de los módulos A y B · Autoría: Nadibeth Buiz
import { computed } from 'vue'
import { useRoute } from 'vue-router'
import { PENDIENTES } from '@/config/menu'
import Icono from '@/components/Icono.vue'

const route = useRoute()
const p = computed(() => PENDIENTES[String(route.params.clave)])
</script>

<template>
  <section class="tarjeta marcador">
    <span class="ico"><Icono nombre="montana" :tam="26" /></span>
    <span class="chip" :class="p?.modulo === 'A' ? 'naranja' : 'morado'">Módulo {{ p?.modulo }} · {{ p?.autor }}</span>
    <h2>{{ p?.titulo ?? 'Pantalla en construcción' }}</h2>
    <p class="tenue">Esta pantalla la está desarrollando <b>{{ p?.autor }}</b>. Cuando la entregue, su ruta reemplaza a este marcador en <code>router/index.ts</code> y <code>config/menu.ts</code>.</p>
  </section>
</template>

<style scoped>
.marcador { max-width: 620px; margin: 40px auto; text-align: center; display: flex; flex-direction: column; align-items: center; gap: 10px; padding: 34px; }
.ico { width: 56px; height: 56px; border-radius: 14px; background: var(--primario-suave); color: var(--primario); display: grid; place-items: center; }
</style>
