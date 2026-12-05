<script setup lang="ts">
// M-15 a M-19 (y los de A y B) · Pantalla genérica de reportes · Autoría: Nadibeth Buiz
// Toma la definición del reporte de config/reportes.ts, pide los datos al backend y los
// muestra en la tabla reutilizable con «Exportar PDF».
import { computed, ref, watch } from 'vue'
import { useRoute } from 'vue-router'
import { http, mensajeError } from '@/api/http'
import { buscarReporte } from '@/config/reportes'
import { sesion } from '@/stores/sesion'
import TablaDatos from '@/components/TablaDatos.vue'

const route = useRoute()
const reporte = computed(() => buscarReporte(String(route.params.codigo)))
const filas = ref<Record<string, unknown>[]>([])
const error = ref('')
const cargando = ref(false)

async function cargar() {
  filas.value = []
  error.value = ''
  const r = reporte.value
  if (!r || !r.disponible) return
  cargando.value = true
  try {
    const { data } = await http.get(`/${r.modulo.toLowerCase()}/reportes/${r.codigo}`)
    let datos = data as Record<string, unknown>[]
    // Un comercio o un guía solo ve sus propias filas (REP-C-02 y REP-C-05)
    const u = sesion.usuario
    if (u && r.soloPropias?.roles.includes(u.tipoActor)) {
      datos = datos.filter((f) => Number(f[r.soloPropias!.columna]) === u.idUsuario)
    }
    filas.value = datos
  } catch (e) {
    error.value = mensajeError(e)
  } finally {
    cargando.value = false
  }
}

watch(() => route.params.codigo, cargar, { immediate: true })
const generado = new Date().toLocaleString('es-VE', { dateStyle: 'long', timeStyle: 'short' })
</script>

<template>
  <section v-if="reporte">
    <p class="miga">Reportes · Módulo {{ reporte.modulo }} · {{ reporte.autor }}</p>
    <h1>{{ reporte.codigo.toUpperCase() }} · {{ reporte.titulo }}</h1>
    <p v-if="reporte.pregunta" class="pregunta">{{ reporte.pregunta }}</p>
    <p class="solo-imprimir tenue">Generado el {{ generado }} por {{ sesion.usuario?.nombre }}</p>

    <div v-if="!reporte.disponible" class="tarjeta aviso">
      Este reporte pertenece al módulo {{ reporte.modulo }} y lo está desarrollando {{ reporte.autor }}.
    </div>
    <p v-else-if="cargando" class="tenue">Cargando…</p>
    <p v-else-if="error" class="alerta error">{{ error }}</p>
    <TablaDatos v-else :filas="filas" :columnas="reporte.columnas" :titulo="reporte.titulo" />
  </section>
</template>

<style scoped>
.pregunta { font-style: italic; color: #4a5a6a; max-width: 900px; }
.aviso { padding: 18px; }
</style>
