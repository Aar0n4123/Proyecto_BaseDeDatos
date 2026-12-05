<script setup lang="ts">
// M-05 · Panel del oferente: servicios publicados · REQ-C-06 (R) · Autoría: Nadibeth Buiz
import { onMounted, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import TablaDatos from '@/components/TablaDatos.vue'

const filas = ref<Record<string, unknown>[]>([])
const error = ref('')
onMounted(async () => {
  try {
    filas.value = (await http.get(`/c/usuarios/${sesion.usuario!.idUsuario}/servicios`)).data
  } catch (e) {
    error.value = mensajeError(e)
  }
})
</script>

<template>
  <section>
    <h1>Mis servicios</h1>
    <p class="tenue">REQ-C-06 · Servicios que ofreces, con cuántas veces se reservaron y en cuántas experiencias aparecen.</p>
    <p v-if="error" class="alerta error">{{ error }}</p>
    <TablaDatos :filas="filas" titulo="Mis servicios" :columnas="[
      { clave: 'codigoservicio', titulo: 'Código' }, { clave: 'nombreservicio', titulo: 'Servicio' },
      { clave: 'tipologia', titulo: 'Tipología' }, { clave: 'precio', titulo: 'Precio', tipo: 'dinero' },
      { clave: 'reservas', titulo: 'Reservas', tipo: 'numero' }, { clave: 'enexperiencias', titulo: 'En experiencias', tipo: 'numero' },
      { clave: 'descripcion', titulo: 'Descripción' }]" />
  </section>
</template>
