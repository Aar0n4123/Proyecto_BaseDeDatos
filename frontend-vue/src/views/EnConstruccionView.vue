<script setup lang="ts">
// Marcador para las pantallas de los módulos A y B · Autoría: Nadibeth Buiz
import { computed } from 'vue'
import { useRoute } from 'vue-router'
import { PENDIENTES } from '@/config/menu'

const route = useRoute()
const p = computed(() => PENDIENTES[String(route.params.clave)])
</script>

<template>
  <section class="tarjeta" style="padding: 24px; max-width: 640px">
    <h1>{{ p?.titulo ?? 'Pantalla en construcción' }}</h1>
    <p>Esta pantalla pertenece al <strong>módulo {{ p?.modulo }}</strong> y la está desarrollando <strong>{{ p?.autor }}</strong>.</p>
    <p class="tenue">Cuando el autor la entregue, su ruta reemplaza a este marcador en <code>router/index.ts</code> y <code>config/menu.ts</code>.</p>
  </section>
</template>
