<script setup lang="ts">
// Vistas del módulo C (06a_vistas_consultas.sql, sección C) · Autoría: Nadibeth Buiz
// Explorador para la defensa: elige una vista y la muestra completa en la tabla reutilizable.
import { ref, watch } from 'vue'
import { http, mensajeError } from '@/api/http'
import TablaDatos from '@/components/TablaDatos.vue'

const VISTAS = [
  ['usuarios', 'v_usuario_actor · Cuentas y su tipo de actor (REQ-C-01)'],
  ['visitantes', 'v_visitante_perfil · Perfil del visitante (REQ-C-02)'],
  ['guias', 'v_guia_ficha · Ficha del guía (REQ-C-03)'],
  ['comercios', 'v_comercio_ficha · Ficha del comercio (REQ-C-04)'],
  ['instituciones', 'v_institucion_funcionarios · Instituciones y enlace (REQ-C-05)'],
  ['servicios', 'v_servicio_oferente · Servicios por oferente (REQ-C-06)'],
  ['experiencias', 'v_experiencia_detalle · Experiencias (REQ-C-07)'],
  ['credenciales', 'v_credencial_detalle · Credenciales (REQ-C-08)'],
  ['credenciales-del-dia', 'v_credenciales_del_dia · Credenciales de hoy por validador'],
]
const elegida = ref('usuarios')
const filas = ref<Record<string, unknown>[]>([])
const error = ref('')

watch(elegida, async (v) => {
  error.value = ''
  try {
    filas.value = (await http.get(`/c/vistas/${v}`)).data
  } catch (e) {
    error.value = mensajeError(e)
  }
}, { immediate: true })
</script>

<template>
  <section>
    <h1>Vistas del módulo C</h1>
    <select v-model="elegida" style="min-width: 420px; margin: 8px 0">
      <option v-for="[clave, nombre] in VISTAS" :key="clave" :value="clave">{{ nombre }}</option>
    </select>
    <p v-if="error" class="alerta error">{{ error }}</p>
    <TablaDatos :filas="filas" :titulo="elegida" />
  </section>
</template>
