<script setup lang="ts">
// M-21 · VA-C-05 · Bandeja de trabajo del funcionario · Autoría: Nadibeth Buiz
// Tres secciones: por confirmar, en mi gestión (resalta lo que vence en 3 días) e historial.
import { computed, onMounted, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import TablaDatos from '@/components/TablaDatos.vue'
import type { Columna } from '@/config/reportes'

type Fila = Record<string, unknown>
const filas = ref<Fila[]>([])
const error = ref('')

const seccion = (n: number) => computed(() => filas.value.filter((f) => Number(f.seccion) === n))
const porConfirmar = seccion(1)
const enGestion = seccion(2)
const historial = seccion(3)

const base: Columna[] = [
  { clave: 'numeroreporte', titulo: 'N.º', tipo: 'numero' }, { clave: 'severidad', titulo: 'Severidad' },
  { clave: 'estatus', titulo: 'Estatus' }, { clave: 'afecta', titulo: 'Afecta' }, { clave: 'narrativa', titulo: 'Narrativa' },
  { clave: 'fechahoradeteccion', titulo: 'Detectada', tipo: 'fechahora' },
  { clave: 'fecharesolucionvigente', titulo: 'Resolución vigente', tipo: 'fechahora' },
]

onMounted(async () => {
  try {
    filas.value = (await http.get(`/c/funcionarios/${encodeURIComponent(sesion.usuario!.identificador)}/bandeja`)).data
  } catch (e) {
    error.value = mensajeError(e)
  }
})
</script>

<template>
  <section>
    <h1>Bandeja del funcionario</h1>
    <p class="tenue">VA-C-05 · Las acciones de confirmar, prorrogar y cerrar las completa el módulo B (REQ-B-07, REQ-B-08).</p>
    <p v-if="error" class="alerta error">{{ error }}</p>

    <h2>1 · Reportes por confirmar <span class="etiqueta">{{ porConfirmar.length }}</span></h2>
    <TablaDatos :filas="porConfirmar" titulo="Por confirmar" :columnas="base" :por-pagina="5" />

    <h2>2 · Incidencias en mi gestión <span class="etiqueta">{{ enGestion.length }}</span></h2>
    <p class="tenue">Resaltadas: vencen en los próximos 3 días (prorrogar o cerrar).</p>
    <TablaDatos :filas="enGestion" titulo="En mi gestión" :por-pagina="5" :resaltar="(f) => !!f.venceentresdias"
                :columnas="[...base, { clave: 'venceentresdias', titulo: 'Vence en 3 días', tipo: 'logico' }]" />

    <h2>3 · Historial de mi institución <span class="etiqueta">{{ historial.length }}</span></h2>
    <TablaDatos :filas="historial" titulo="Historial" :por-pagina="5"
                :columnas="[...base, { clave: 'gestor', titulo: 'Gestionó' }, { clave: 'fechahoracierre', titulo: 'Cierre', tipo: 'fechahora' }]" />
  </section>
</template>
