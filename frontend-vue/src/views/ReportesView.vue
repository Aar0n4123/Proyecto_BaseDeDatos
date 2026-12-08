<script setup lang="ts">
// Catálogo de reportes que puede consultar el rol conectado (de los tres módulos) · Autoría: Nadibeth Buiz
import { computed } from 'vue'
import { RouterLink } from 'vue-router'
import { sesion } from '@/stores/sesion'
import { ui } from '@/stores/ui'
import { REPORTES } from '@/config/reportes'
import Icono from '@/components/Icono.vue'

const ICONO: Record<string, string> = {
  'rep-b-01': 'incidencia',
  'rep-b-02': 'tramo',
  'rep-b-03': 'bus',
  'rep-b-04': 'ruta',
  'rep-c-01': 'hito',
  'rep-c-02': 'servicios',
  'rep-c-03': 'guias',
  'rep-c-04': 'usuarios',
  'rep-c-05': 'validar',
}
const mios = computed(() => {
  const q = ui.busqueda.trim().toLowerCase()
  return REPORTES.filter((r) => r.roles.includes(sesion.usuario!.tipoActor) && (!q || `${r.codigo} ${r.titulo} ${r.pregunta}`.toLowerCase().includes(q)))
})
const verVistas = computed(() => ['institucion', 'funcionario'].includes(sesion.usuario!.tipoActor))
</script>

<template>
  <div class="rejilla-rep">
    <RouterLink v-for="r in mios" :key="r.codigo" :to="r.disponible ? `/reportes/${r.codigo}` : '/reportes'" class="tarjeta rep" :class="{ pendiente: !r.disponible }">
      <div class="fila entre">
        <span class="ico" :class="'mod-' + r.modulo"><Icono :nombre="ICONO[r.codigo] ?? 'reportes'" :tam="18" /></span>
        <span class="pastilla-rep">{{ r.codigo.toUpperCase() }}</span>
      </div>
      <h3>{{ r.titulo }}</h3>
      <p class="peq tenue">{{ r.pregunta || 'Pendiente de entrega por su autor.' }}</p>
      <small class="autor">Módulo {{ r.modulo }} · {{ r.autor }}<span v-if="!r.disponible"> · en construcción</span></small>
    </RouterLink>
    <RouterLink v-if="verVistas" to="/c/vistas" class="tarjeta rep">
      <div class="fila entre"><span class="ico mod-C"><Icono nombre="documento" :tam="18" /></span><span class="pastilla-rep">VISTAS</span></div>
      <h3>Vistas del módulo C</h3>
      <p class="peq tenue">Explorador de las nueve vistas de 06a (usuarios, actores, servicios, experiencias y credenciales).</p>
      <small class="autor">Módulo C · Nadibeth Buiz</small>
    </RouterLink>
  </div>
</template>

<style scoped>
.rejilla-rep { display: grid; grid-template-columns: repeat(auto-fill, minmax(280px, 1fr)); gap: 16px; }
.rep { display: flex; flex-direction: column; gap: 8px; text-decoration: none; color: inherit; transition: border-color .15s, box-shadow .15s, transform .15s; }
.rep:hover { border-color: #b7c4ea; box-shadow: var(--sombra-alta); transform: translateY(-1px); }
.rep.pendiente { opacity: .6; pointer-events: none; }
.ico { width: 38px; height: 38px; border-radius: 10px; display: grid; place-items: center; }
.mod-C { background: var(--primario-suave); color: var(--primario); }
.mod-A { background: var(--naranja-suave); color: var(--naranja); }
.mod-B { background: var(--morado-suave); color: var(--morado); }
.autor { margin-top: auto; color: var(--tenue); font-size: 11.5px; }
</style>
