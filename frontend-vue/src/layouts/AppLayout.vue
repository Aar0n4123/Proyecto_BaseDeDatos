<script setup lang="ts">
// Marco de la aplicación: menú lateral según el rol y barra superior · Autoría: Nadibeth Buiz
import { computed } from 'vue'
import { RouterLink, RouterView, useRouter } from 'vue-router'
import { sesion, NOMBRE_ACTOR } from '@/stores/sesion'
import { menuDe, type OpcionMenu } from '@/config/menu'

const router = useRouter()

const grupos = computed(() => {
  const u = sesion.usuario
  if (!u) return [] as [string, OpcionMenu[]][]
  const mapa = new Map<string, OpcionMenu[]>()
  for (const o of menuDe(u.tipoActor)) {
    if (!mapa.has(o.grupo)) mapa.set(o.grupo, [])
    mapa.get(o.grupo)!.push(o)
  }
  return [...mapa.entries()]
})

function salir() {
  sesion.cerrar()
  router.push({ name: 'login' })
}
</script>

<template>
  <div class="marco">
    <aside class="lateral no-imprimir">
      <div class="marca">
        <span class="marca-logo">RV</span>
        <div>
          <strong>RutasVenezuela</strong>
          <small>Grupo 5 · UCAB</small>
        </div>
      </div>
      <nav>
        <div v-for="[grupo, opciones] in grupos" :key="grupo" class="grupo">
          <p class="grupo-titulo">{{ grupo }}</p>
          <RouterLink v-for="o in opciones" :key="o.ruta" :to="o.ruta" class="opcion" :class="'mod-' + o.modulo"
                      :title="o.autor ? 'Módulo ' + o.modulo + ' · ' + o.autor : ''">
            {{ o.titulo }}
          </RouterLink>
        </div>
      </nav>
    </aside>

    <div class="principal">
      <header class="barra no-imprimir">
        <div>
          <strong>{{ sesion.usuario?.nombre }}</strong>
          <span class="etiqueta">{{ sesion.usuario ? NOMBRE_ACTOR[sesion.usuario.tipoActor] : '' }}</span>
          <small class="tenue">{{ sesion.usuario?.identificador }}</small>
        </div>
        <button class="boton secundario" @click="salir">Cerrar sesión</button>
      </header>
      <main class="contenido">
        <RouterView />
      </main>
    </div>
  </div>
</template>

<style scoped>
.marco { display: flex; min-height: 100vh; }
.lateral { width: 270px; background: #0f2a4a; color: #dce8f5; padding: 18px 12px; flex-shrink: 0; overflow-y: auto; }
.marca { display: flex; gap: 10px; align-items: center; padding: 0 8px 18px; border-bottom: 1px solid #23456e; margin-bottom: 12px; }
.marca-logo { width: 38px; height: 38px; border-radius: 10px; background: #2b7bb9; color: #fff; display: grid; place-items: center; font-weight: 700; }
.marca strong { display: block; color: #fff; }
.marca small { color: #8fb3d9; }
.grupo { margin-bottom: 14px; }
.grupo-titulo { font-size: 11px; text-transform: uppercase; letter-spacing: .08em; color: #8fb3d9; margin: 8px 8px 4px; }
.opcion { display: block; padding: 7px 10px; border-radius: 8px; color: #dce8f5; text-decoration: none; font-size: 14px; border-left: 3px solid transparent; }
.opcion:hover { background: #1b3b62; }
.opcion.router-link-exact-active { background: #2b7bb9; color: #fff; }
.mod-A { border-left-color: #e8742c; }
.mod-B { border-left-color: #7b4fc9; }
.mod-C { border-left-color: #4fb0e8; }
.principal { flex: 1; display: flex; flex-direction: column; min-width: 0; }
.barra { display: flex; justify-content: space-between; align-items: center; padding: 12px 24px; background: #fff; border-bottom: 1px solid #e3e9ef; gap: 12px; }
.barra .etiqueta { margin: 0 8px; }
.contenido { padding: 24px; }
</style>
