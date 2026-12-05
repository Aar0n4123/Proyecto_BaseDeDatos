<script setup lang="ts">
// Vistas del módulo C (06a_vistas_consultas.sql, sección C) · Autoría: Nadibeth Buiz
// Explorador para la defensa: elige una vista y la muestra completa en la tabla reutilizable
// (búsqueda, orden por columna, paginado, CSV y PDF).
import { ref, watch } from 'vue'
import { http, mensajeError } from '@/api/http'
import TablaDatos from '@/components/TablaDatos.vue'
import Icono from '@/components/Icono.vue'

const VISTAS: [string, string, string][] = [
  ['usuarios', 'v_usuario_actor', 'Cuentas y su tipo de actor (REQ-C-01)'],
  ['visitantes', 'v_visitante_perfil', 'Perfil del visitante (REQ-C-02)'],
  ['guias', 'v_guia_ficha', 'Ficha del guía (REQ-C-03)'],
  ['comercios', 'v_comercio_ficha', 'Ficha del comercio, sin cuenta bancaria (REQ-C-04)'],
  ['instituciones', 'v_institucion_funcionarios', 'Instituciones y su enlace (REQ-C-05)'],
  ['servicios', 'v_servicio_oferente', 'Servicios por oferente (REQ-C-06)'],
  ['experiencias', 'v_experiencia_detalle', 'Experiencias con precio final y vigencia (REQ-C-07)'],
  ['credenciales', 'v_credencial_detalle', 'Credenciales con visitante, objeto y validador (REQ-C-08)'],
  ['credenciales-del-dia', 'v_credenciales_del_dia', 'Credenciales de hoy por validador'],
]
const elegida = ref('usuarios')
const filas = ref<Record<string, unknown>[]>([])
const error = ref('')

watch(elegida, async (v) => {
  error.value = ''
  try { filas.value = (await http.get(`/c/vistas/${v}`)).data } catch (e) { error.value = mensajeError(e) }
}, { immediate: true })
</script>

<template>
  <div class="vistas">
    <nav class="tarjeta lista no-imprimir">
      <button v-for="[clave, nombre, desc] in VISTAS" :key="clave" :class="{ activa: elegida === clave }" @click="elegida = clave">
        <Icono nombre="documento" :tam="15" /><span><b class="mono">{{ nombre }}</b><small>{{ desc }}</small></span>
      </button>
    </nav>
    <section class="tarjeta">
      <h2 class="mono">{{ VISTAS.find((v) => v[0] === elegida)?.[1] }}</h2>
      <small class="sub">{{ VISTAS.find((v) => v[0] === elegida)?.[2] }} · {{ filas.length }} filas</small>
      <p v-if="error" class="aviso error">{{ error }}</p>
      <TablaDatos :filas="filas" :titulo="elegida" />
    </section>
  </div>
</template>

<style scoped>
.vistas { display: grid; grid-template-columns: 290px minmax(0, 1fr); gap: 16px; align-items: start; }
.lista { padding: 8px; display: flex; flex-direction: column; gap: 2px; position: sticky; top: 84px; }
.lista button { display: flex; gap: 9px; align-items: flex-start; text-align: left; border: 0; background: transparent; padding: 8px 10px; border-radius: 8px; cursor: pointer; color: var(--texto-2); }
.lista button:hover { background: #f4f6fb; }
.lista button.activa { background: var(--primario-suave); color: var(--primario); }
.lista span { display: flex; flex-direction: column; }
.lista b { font-size: 11.5px; }
.lista small { font-size: 11px; color: var(--tenue); }
@media (max-width: 1000px) { .vistas { grid-template-columns: 1fr; } .lista { position: static; } }
</style>
