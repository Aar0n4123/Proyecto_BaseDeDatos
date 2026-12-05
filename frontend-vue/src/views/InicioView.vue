<script setup lang="ts">
// Inicio según el rol · Autoría: Nadibeth Buiz
// Comercio, guía e institución → panel del oferente (M-05). Visitante → su resumen.
// (El funcionario entra directo a su bandeja, M-21; lo resuelve el router.)
import { computed } from 'vue'
import { sesion } from '@/stores/sesion'
import PanelOferenteView from './c/PanelOferenteView.vue'
import InicioVisitante from './c/InicioVisitanteView.vue'

const oferente = computed(() => ['comercio', 'guia', 'institucion'].includes(sesion.usuario?.tipoActor ?? ''))
</script>

<template>
  <PanelOferenteView v-if="oferente" />
  <InicioVisitante v-else />
</template>
