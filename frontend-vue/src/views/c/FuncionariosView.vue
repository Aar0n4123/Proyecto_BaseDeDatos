<script setup lang="ts">
// M-20 · Funcionarios de la institución y su enlace · REQ-C-05 y REQ-C-09 (R) · Autoría: Nadibeth Buiz
import { onMounted, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import TablaDatos from '@/components/TablaDatos.vue'

const filas = ref<Record<string, unknown>[]>([])
const error = ref('')
onMounted(async () => {
  try {
    // La institución se identifica con su RIF, que es su identificador de sesión
    filas.value = (await http.get(`/c/instituciones/${encodeURIComponent(sesion.usuario!.identificador)}/funcionarios`)).data
  } catch (e) {
    error.value = mensajeError(e)
  }
})
</script>

<template>
  <section>
    <h1>Funcionarios y enlace</h1>
    <p class="tenue">REQ-C-09 · El enlace es uno de los funcionarios de la institución (RR-C-14).</p>
    <p v-if="error" class="alerta error">{{ error }}</p>
    <TablaDatos :filas="filas" titulo="Funcionarios" :resaltar="(f) => !!f.esenlace" :columnas="[
      { clave: 'cedulafuncionario', titulo: 'Cédula' }, { clave: 'nombres', titulo: 'Nombres' },
      { clave: 'apellidos', titulo: 'Apellidos' }, { clave: 'cargo', titulo: 'Cargo' },
      { clave: 'correoinstitucional', titulo: 'Correo' }, { clave: 'esenlace', titulo: 'Enlace', tipo: 'logico' },
      { clave: 'incidenciasgestionadas', titulo: 'Incidencias gestionadas', tipo: 'numero' }]" />
  </section>
</template>
