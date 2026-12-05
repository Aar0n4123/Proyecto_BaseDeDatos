<script setup lang="ts">
// Inicio según el rol · Autoría: Nadibeth Buiz
// Muestra accesos directos del rol y, al visitante con un recorrido en curso, las
// experiencias sugeridas para esa ruta (VA-C-03).
import { computed, onMounted, ref } from 'vue'
import { RouterLink } from 'vue-router'
import { http } from '@/api/http'
import { sesion, NOMBRE_ACTOR } from '@/stores/sesion'
import { menuDe } from '@/config/menu'

const accesos = computed(() => (sesion.usuario ? menuDe(sesion.usuario.tipoActor).filter((o) => o.ruta !== '/' && o.grupo !== 'Reportes') : []))
const reportes = computed(() => (sesion.usuario ? menuDe(sesion.usuario.tipoActor).filter((o) => o.grupo === 'Reportes') : []))
const sugeridas = ref<Record<string, unknown>[]>([])

onMounted(async () => {
  const u = sesion.usuario
  if (u?.tipoActor === 'visitante') {
    try {
      sugeridas.value = (await http.get(`/c/usuarios/${u.idUsuario}/experiencias-sugeridas`)).data
    } catch {
      sugeridas.value = []
    }
  }
})
</script>

<template>
  <section>
    <h1>Hola, {{ sesion.usuario?.nombre }}</h1>
    <p class="tenue">Entraste como {{ sesion.usuario ? NOMBRE_ACTOR[sesion.usuario.tipoActor].toLowerCase() : '' }}. Esto es lo que puedes hacer:</p>

    <div v-if="sugeridas.length" class="tarjeta sugerencia">
      <h2>Experiencias para tu recorrido en curso</h2>
      <p class="tenue">VA-C-03 · Vigentes hoy en la ruta que estás recorriendo; primero las de guías que hablan tu idioma.</p>
      <ul>
        <li v-for="(s, i) in sugeridas" :key="i">
          <strong>{{ s.titulo }}</strong> en «{{ s.recorridoencurso }}» con {{ s.guia }}
          <span v-if="s.guiahablasuidioma" class="etiqueta">habla {{ s.idiomavisitante }}</span>
          — {{ Number(s.preciocondescuento).toLocaleString('es-VE', { style: 'currency', currency: 'USD' }) }}
          <span v-if="s.codigopromocional">· código <code>{{ s.codigopromocional }}</code></span>
        </li>
      </ul>
    </div>

    <div class="cuadricula">
      <RouterLink v-for="o in accesos" :key="o.ruta" :to="o.ruta" class="tarjeta acceso" :class="'mod-' + o.modulo">
        <strong>{{ o.titulo }}</strong>
        <small class="tenue">Módulo {{ o.modulo }}<span v-if="o.autor"> · {{ o.autor }}</span></small>
      </RouterLink>
    </div>

    <template v-if="reportes.length">
      <h2>Reportes disponibles</h2>
      <div class="cuadricula">
        <RouterLink v-for="o in reportes" :key="o.ruta" :to="o.ruta" class="tarjeta acceso" :class="'mod-' + o.modulo">
          <strong>{{ o.titulo }}</strong>
          <small class="tenue">{{ o.autor }}</small>
        </RouterLink>
      </div>
    </template>
  </section>
</template>

<style scoped>
.cuadricula { display: grid; grid-template-columns: repeat(auto-fill, minmax(230px, 1fr)); gap: 12px; margin: 14px 0 24px; }
.acceso { padding: 14px 16px; text-decoration: none; color: inherit; display: flex; flex-direction: column; gap: 6px; border-left: 4px solid #cfe3f2; }
.acceso:hover { box-shadow: 0 4px 14px rgba(15, 42, 74, .12); }
.mod-A { border-left-color: #e8742c; } .mod-B { border-left-color: #7b4fc9; } .mod-C { border-left-color: #2b7bb9; }
.sugerencia { padding: 16px 20px; border-left: 4px solid #e8b02c; margin: 12px 0; }
.sugerencia ul { margin: 8px 0 0 18px; }
</style>
