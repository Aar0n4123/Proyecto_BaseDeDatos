<script setup lang="ts">
// Marco de la aplicación (prototipos M-03 a M-21) · Autoría: Nadibeth Buiz
// Menú lateral azul marino con la pastilla del rol y la tarjeta del usuario; barra superior con
// migas, título, buscador, campana de notificaciones y las acciones que cada pantalla coloca en
// #acciones-barra (con <Teleport>).
import { computed, onMounted, ref, watch } from 'vue'
import { RouterLink, RouterView, useRoute, useRouter } from 'vue-router'
import { sesion, NOMBRE_ACTOR } from '@/stores/sesion'
import { ui } from '@/stores/ui'
import { menuDe, PASTILLA_ROL } from '@/config/menu'
import { http } from '@/api/http'
import { haceCuanto } from '@/lib/formato'
import Icono from '@/components/Icono.vue'
import Avatar from '@/components/Avatar.vue'

const route = useRoute()
const router = useRouter()
const opciones = computed(() => (sesion.usuario ? menuDe(sesion.usuario.tipoActor) : []))

function activa(ruta: string) {
  const [camino, consulta] = ruta.split('?')
  if (camino === '/') return route.path === '/'
  if (consulta) return route.path === camino && route.fullPath.includes(consulta)
  if (route.path === camino) return !opciones.value.some((o) => o.ruta.startsWith(camino + '?') && route.fullPath.includes(o.ruta.split('?')[1]!))
  return route.path.startsWith(camino + '/')
}

const TITULO_INICIO: Record<string, string> = { comercio: 'Panel del comercio', guia: 'Panel del guía', institucion: 'Panel de la institución' }
const titulo = computed(() => {
  if (route.name === 'inicio' && sesion.usuario) {
    return TITULO_INICIO[sesion.usuario.tipoActor] ?? `Hola, ${sesion.usuario.nombre.split(' ')[0]}`
  }
  if (route.path === '/c/mi-ficha' && sesion.usuario) return TITULO_FICHA[sesion.usuario.tipoActor] ?? 'Mi ficha'
  return String(route.meta.titulo ?? '')
})
const TITULO_FICHA: Record<string, string> = { comercio: 'Perfil del comercio', guia: 'Mi ficha de guía', institucion: 'Perfil institucional', funcionario: 'Mi perfil' }
const migas = computed(() => String(route.meta.miga ?? 'Inicio'))
const placeholder = computed(() => String(route.meta.buscar ?? 'Buscar hitos, rutas o servicios'))
watch(() => route.path, () => {
  ui.busqueda = ''
  abiertas.value = false
})

// ---- Notificaciones (VA-B-01 / M-45 · tabla NOTIFICACION del módulo B; todos los roles excepto auditor)
const tieneNotifs = computed(() => !!sesion.usuario && sesion.usuario.tipoActor !== 'auditor')
const notifs = ref<Record<string, unknown>[]>([])
const abiertas = ref(false)
const sinLeer = computed(() => notifs.value.filter((n) => n.estatuslectura !== 'leído').length)
async function cargarNotificaciones() {
  if (!tieneNotifs.value || !sesion.usuario) {
    notifs.value = []
    return
  }
  try {
    notifs.value = (await http.get('/b/notificaciones')).data
  } catch {
    notifs.value = []
  }
}
async function alternarNotificaciones() {
  abiertas.value = !abiertas.value
  if (abiertas.value) await cargarNotificaciones()
}
async function marcarNotifLeida(n: Record<string, unknown>) {
  if (n.estatuslectura === 'leído') return
  const id = Number(n.idnotificacion)
  if (!id) return
  try {
    await http.post(`/b/notificaciones/${id}/leer`)
    n.estatuslectura = 'leído'
  } catch { /* no crítico */ }
}
async function marcarTodasNotifsLeidas() {
  if (!sinLeer.value) return
  try {
    await http.post('/b/notificaciones/leer-todas')
    notifs.value = notifs.value.map((n) => ({ ...n, estatuslectura: 'leído' }))
  } catch { /* no crítico */ }
}
watch(() => ui.notifsTick, cargarNotificaciones)
onMounted(cargarNotificaciones)

function salir() {
  sesion.cerrar()
  router.push({ name: 'login' })
}
</script>

<template>
  <div class="marco">
    <aside class="lateral no-imprimir">
      <RouterLink to="/" class="marca" aria-label="RutasVenezuela, ir al inicio">
        <span class="marca-logo"><Icono nombre="ubicacion" :tam="17" :grosor="2.2" /></span>
        <span class="marca-txt">Rutas<b>Venezuela</b></span>
      </RouterLink>
      <span v-if="sesion.usuario" class="pastilla-rol">• {{ PASTILLA_ROL[sesion.usuario.tipoActor] }}</span>

      <nav>
        <RouterLink v-for="o in opciones" :key="o.ruta" :to="o.ruta" class="opcion" :class="{ activa: activa(o.ruta), pendiente: o.ruta.startsWith('/pendiente/') }"
                    :title="o.autor ? `Módulo ${o.modulo} · ${o.autor}` : ''">
          <Icono :nombre="o.icono" :tam="17" />
          <span>{{ o.titulo }}</span>
        </RouterLink>
      </nav>

      <div class="paisaje" aria-hidden="true">
        <svg viewBox="0 0 240 120" preserveAspectRatio="xMidYMax slice">
          <g fill="#fff" opacity=".5"><circle cx="30" cy="20" r=".9" /><circle cx="78" cy="12" r=".7" /><circle cx="130" cy="26" r="1" /><circle cx="190" cy="10" r=".8" /><circle cx="214" cy="34" r=".6" /><circle cx="160" cy="44" r=".6" /></g>
          <path d="M0 120V84l22-14 18 10 26-30 20 22 16-10 30 26 22-18 26 16 20-12 22 14 18-8v40z" fill="#fff" opacity=".045" />
          <path d="M0 120V98l30-10 24 8 34-16 28 14 30-10 34 12 26-8 34 10v22z" fill="#fff" opacity=".05" />
        </svg>
      </div>

      <div v-if="sesion.usuario" class="usuario">
        <Avatar :nombre="sesion.usuario.nombre" :tam="32" />
        <div class="usuario-txt">
          <strong>{{ sesion.usuario.nombre }}</strong>
          <small>{{ NOMBRE_ACTOR[sesion.usuario.tipoActor] }}</small>
        </div>
        <button class="salir" title="Cerrar sesión" aria-label="Cerrar sesión" @click="salir"><Icono nombre="salir" :tam="17" /></button>
      </div>
    </aside>

    <div class="principal">
      <header class="barra no-imprimir">
        <div class="titulos">
          <small class="migas">{{ migas }}</small>
          <h1>{{ titulo }}</h1>
        </div>
        <div class="barra-der">
          <label v-if="route.meta.buscar !== false" class="buscador">
            <Icono nombre="buscar" :tam="15" />
            <input v-model="ui.busqueda" type="search" :placeholder="placeholder" :aria-label="placeholder" />
          </label>
          <div v-if="tieneNotifs" class="campana-caja">
            <button class="campana" :class="{ abierta: abiertas }" aria-label="Notificaciones" @click="alternarNotificaciones">
              <Icono nombre="campana" :tam="17" />
              <span v-if="sinLeer" class="punto-rojo" />
            </button>
            <div v-if="abiertas" class="notifs">
              <header>
                <strong>Notificaciones</strong>
                <div class="notifs-cab-der">
                  <small>{{ sinLeer }} sin leer</small>
                  <button v-if="sinLeer" type="button" class="link-mini" @click="marcarTodasNotifsLeidas">Marcar todas</button>
                </div>
              </header>
              <p v-if="!notifs.length" class="vacio">No tienes notificaciones.</p>
              <article
                v-for="n in notifs.slice(0, 8)"
                :key="String(n.idnotificacion)"
                :class="{ nueva: n.estatuslectura !== 'leído' }"
                @click="marcarNotifLeida(n)"
              >
                <strong>{{ n.titulo }}</strong>
                <p>{{ n.mensaje }}</p>
                <small>{{ haceCuanto(n.fechahoraemision) }}</small>
              </article>
              <footer class="notifs-pie">
                <RouterLink to="/b/notificaciones" @click="abiertas = false">
                  Abrir centro de notificaciones (M-45) →
                </RouterLink>
              </footer>
            </div>
          </div>
          <div id="acciones-barra" class="acciones" />
        </div>
      </header>
      <main class="contenido">
        <RouterView />
      </main>
    </div>

    <div class="avisos" aria-live="polite">
      <div v-for="a in ui.avisos" :key="a.id" class="toast" :class="a.tipo">
        <Icono :nombre="a.tipo === 'error' ? 'incidencia' : a.tipo === 'info' ? 'info' : 'check'" :tam="16" />
        <span>{{ a.texto }}</span>
      </div>
    </div>
  </div>
</template>

<style scoped>
.marco { display: flex; min-height: 100vh; }
.lateral { width: 232px; flex-shrink: 0; position: sticky; top: 0; height: 100vh; display: flex; flex-direction: column;
  background: linear-gradient(180deg, #15276a 0%, #0f1d4d 55%, #0b1640 100%); color: #c9d3ee; padding: 18px 12px 12px; overflow: hidden; }
.marca { display: flex; align-items: center; gap: 9px; text-decoration: none; padding: 0 6px; }
.marca-logo { width: 28px; height: 28px; border-radius: 8px; background: #fff; color: var(--marino-900); display: grid; place-items: center; }
.marca-txt { color: #fff; font-weight: 700; font-size: 15px; letter-spacing: -.01em; }
.marca-txt b { color: var(--oro); font-weight: 700; }
.pastilla-rol { align-self: flex-start; margin: 12px 6px 18px; font-size: 11px; font-weight: 600; color: #e5eaff; background: rgba(255,255,255,.1);
  border: 1px solid rgba(255,255,255,.14); padding: 3px 10px; border-radius: 999px; }
nav { display: flex; flex-direction: column; gap: 2px; position: relative; z-index: 1; overflow-y: auto; }
.opcion { display: flex; align-items: center; gap: 10px; padding: 8px 10px; border-radius: 8px; color: #c9d3ee; text-decoration: none; font-size: 13px; font-weight: 500; }
.opcion:hover { background: rgba(255,255,255,.07); color: #fff; }
.opcion.activa { background: rgba(255,255,255,.13); color: #fff; font-weight: 600; }
.opcion.pendiente span::after { content: ''; display: inline-block; width: 5px; height: 5px; border-radius: 50%; background: rgba(255,255,255,.28); margin-left: 7px; vertical-align: middle; }
.paisaje { position: absolute; left: 0; right: 0; bottom: 0; height: 190px; pointer-events: none; }
.paisaje svg { width: 100%; height: 100%; }
.usuario { margin-top: auto; position: relative; z-index: 1; display: flex; align-items: center; gap: 9px; padding: 10px; border-radius: 10px;
  background: rgba(255,255,255,.08); border: 1px solid rgba(255,255,255,.1); }
.usuario-txt { min-width: 0; flex: 1; }
.usuario-txt strong { display: block; color: #fff; font-size: 12.5px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.usuario-txt small { color: #9fb0dc; font-size: 11px; }
.salir { background: transparent; border: 0; color: #c9d3ee; cursor: pointer; padding: 4px; border-radius: 6px; display: grid; }
.salir:hover { background: rgba(255,255,255,.12); color: #fff; }

.principal { flex: 1; min-width: 0; display: flex; flex-direction: column; }
.barra { display: flex; justify-content: space-between; align-items: center; gap: 16px; padding: 12px 26px; background: #fff; border-bottom: 1px solid var(--borde);
  position: sticky; top: 0; z-index: 10; }
.migas { color: var(--tenue); font-size: 11.5px; }
.titulos h1 { font-size: 19px; }
.barra-der { display: flex; align-items: center; gap: 10px; }
.buscador { display: flex; align-items: center; gap: 7px; border: 1px solid var(--borde); background: #f7f8fb; border-radius: 9px; padding: 7px 11px; width: 270px; color: var(--tenue); }
.buscador input { border: 0; background: transparent; outline: none; width: 100%; font-size: 12.5px; }
.campana-caja { position: relative; }
.campana { position: relative; width: 36px; height: 36px; border-radius: 9px; border: 1px solid var(--borde); background: #fff; display: grid; place-items: center; cursor: pointer; color: var(--texto-2); }
.campana:hover, .campana.abierta { background: #f4f6fb; }
.punto-rojo { position: absolute; top: 7px; right: 8px; width: 7px; height: 7px; border-radius: 50%; background: #e5484d; border: 1.5px solid #fff; }
.notifs { position: absolute; right: 0; top: 44px; width: 330px; max-height: 420px; overflow-y: auto; background: #fff; border: 1px solid var(--borde);
  border-radius: 12px; box-shadow: var(--sombra-alta); z-index: 20; }
.notifs header { display: flex; justify-content: space-between; align-items: baseline; padding: 12px 14px; border-bottom: 1px solid var(--borde); }
.notifs-cab-der { display: flex; align-items: baseline; gap: 10px; }
.link-mini { border: 0; background: transparent; color: var(--primario); font-size: 11px; font-weight: 600; cursor: pointer; padding: 0; }
.link-mini:hover { text-decoration: underline; }
.notifs header small { color: var(--tenue); font-size: 11px; }
.notifs article { padding: 10px 14px; border-bottom: 1px solid #f0f2f6; font-size: 12px; cursor: pointer; }
.notifs article.nueva { background: #f6f8ff; }
.notifs article strong { display: block; font-size: 12.5px; }
.notifs article p { color: var(--texto-2); margin: 2px 0; }
.notifs article small { color: var(--tenue); font-size: 11px; }
.notifs-pie { padding: 10px 14px; text-align: center; border-top: 1px solid var(--borde); background: #fafbfe; position: sticky; bottom: 0; }
.notifs-pie a { font-size: 12px; font-weight: 600; text-decoration: none; color: var(--primario); }
.notifs-pie a:hover { text-decoration: underline; }
.acciones { display: flex; gap: 8px; align-items: center; }
.acciones:empty { display: none; }
.contenido { padding: 22px 26px 32px; }

.avisos { position: fixed; right: 20px; bottom: 20px; display: flex; flex-direction: column; gap: 8px; z-index: 60; }
.toast { display: flex; gap: 9px; align-items: center; background: #0f1d4d; color: #fff; padding: 11px 14px; border-radius: 10px; box-shadow: var(--sombra-alta);
  font-size: 13px; max-width: 420px; animation: entrar .2s ease; }
.toast.exito :deep(svg) { color: #6ee7a0; }
.toast.error { background: #7f1d1d; }
.toast.info :deep(svg) { color: #93c5fd; }
@keyframes entrar { from { transform: translateY(8px); opacity: 0; } }

@media (max-width: 1100px) { .buscador { width: 190px; } }
@media (max-width: 860px) {
  .marco { flex-direction: column; }
  .lateral { width: 100%; height: auto; position: relative; }
  nav { flex-direction: row; flex-wrap: wrap; }
  .paisaje, .usuario { display: none; }
  .barra { flex-wrap: wrap; position: relative; }
}
@media print { .contenido { padding: 0; } }
</style>
