<script setup lang="ts">
// Experiencias promocionales (REQ-C-07 R y CON-07 b) · Autoría: Nadibeth Buiz
// Comercio y guía ven las suyas (las que promueven o dirigen) y pueden crear una nueva (M-06).
// Visitante e institución ven el catálogo completo con su vigencia, filtrable por ruta.
import { computed, onMounted, ref } from 'vue'
import { useRoute } from 'vue-router'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { ui, avisar } from '@/stores/ui'
import { dinero, fecha } from '@/lib/formato'
import Icono from '@/components/Icono.vue'
import Avatar from '@/components/Avatar.vue'
import MiniPaisaje from '@/components/MiniPaisaje.vue'

type Fila = Record<string, any>
const route = useRoute()
const propias = computed(() => ['comercio', 'guia'].includes(sesion.usuario?.tipoActor ?? ''))
const filas = ref<Fila[]>([])
const cargando = ref(true)
const vigencia = ref<'todas' | 'vigente' | 'próxima' | 'vencida'>('vigente')
const rutaSel = ref('')

onMounted(async () => {
  try {
    filas.value = (await http.get(propias.value ? `/c/oferentes/${sesion.usuario!.idUsuario}/experiencias` : '/c/vistas/experiencias')).data
    if (propias.value) vigencia.value = 'todas'
    if (route.query.guia) { ui.busqueda = String(route.query.guia); vigencia.value = 'todas' }
  } catch (e) { avisar(mensajeError(e), 'error') } finally { cargando.value = false }
})

const rutas = computed(() => [...new Set(filas.value.map((f) => f.nombreruta))].sort())
const visibles = computed(() => {
  const q = ui.busqueda.trim().toLowerCase()
  return filas.value.filter((f) =>
    (vigencia.value === 'todas' || f.estadovigencia === vigencia.value) && (!rutaSel.value || f.nombreruta === rutaSel.value) &&
    (!q || `${f.titulo} ${f.nombreruta} ${f.guia} ${f.comerciopromotor ?? ''}`.toLowerCase().includes(q)))
})
const cuenta = (v: string) => filas.value.filter((f) => v === 'todas' || f.estadovigencia === v).length
const TONO: Record<string, string> = { vigente: 'verde', próxima: 'azul', vencida: '' }
const ETQ: Record<string, string> = { vigente: 'Vigente', próxima: 'Programada', vencida: 'Vencida' }
const lista = (s: unknown) => String(s ?? '').split(/ · |;/).map((x) => x.trim()).filter(Boolean)
</script>

<template>
  <Teleport defer to="#acciones-barra">
    <RouterLink v-if="propias" to="/c/experiencias/nueva" class="boton"><Icono nombre="mas" :tam="15" />Nueva experiencia</RouterLink>
  </Teleport>

  <section class="tarjeta filtros">
    <div class="segmento">
      <button v-for="v in (['todas', 'vigente', 'próxima', 'vencida'] as const)" :key="v" :class="{ activo: vigencia === v }" @click="vigencia = v">
        {{ v === 'todas' ? 'Todas' : ETQ[v] + 's' }} · {{ cuenta(v) }}
      </button>
    </div>
    <div class="con-icono selector">
      <Icono nombre="ruta" :tam="14" class="ico-izq" />
      <select v-model="rutaSel" class="entrada"><option value="">Todas las rutas</option><option v-for="r in rutas" :key="r">{{ r }}</option></select>
    </div>
    <small class="tenue derecha">{{ propias ? (sesion.usuario?.tipoActor === 'guia' ? 'Las que diriges (DIRIGE 1,1)' : 'Las que promueve tu comercio (PROMUEVE 0,1)') : 'CON-07 · vigentes cuando hoy está entre la activación y el vencimiento' }}</small>
  </section>

  <p v-if="cargando" class="cargando">Cargando experiencias…</p>
  <p v-else-if="!visibles.length" class="tarjeta vacio">No hay experiencias con esos filtros.</p>
  <div class="rejilla-exp">
    <article v-for="x in visibles" :key="x.titulo + x.fechaactivacion" class="tarjeta exp">
      <div class="exp-img">
        <MiniPaisaje class="exp-foto" :variante="String(x.titulo).length" />
        <span class="chip punto exp-chip" :class="TONO[x.estadovigencia]">{{ ETQ[x.estadovigencia] }}</span>
        <span v-if="Number(x.porcentajedescuento) > 0" class="chip naranja exp-desc">−{{ Number(x.porcentajedescuento) }} %</span>
      </div>
      <h3>{{ x.titulo }}</h3>
      <small class="tenue">{{ x.nombreruta }} · {{ fecha(x.fechaactivacion) }} → {{ fecha(x.fechavencimiento) }}</small>
      <p class="desc">{{ x.descripcion }}</p>
      <div class="fila mini"><Avatar :nombre="x.guia" :tam="20" />Dirige {{ x.guia }}<span v-if="x.comerciopromotor" class="tenue">· promueve {{ x.comerciopromotor }}</span></div>
      <div class="incluye">
        <span v-for="h in lista(x.hitosincluidos)" :key="'h' + h" class="chip azul"><Icono nombre="hito" :tam="11" />{{ h }}</span>
        <span v-for="s in lista(x.serviciosincluidos)" :key="'s' + s" class="chip borde"><Icono nombre="servicios" :tam="11" />{{ s }}</span>
      </div>
      <div class="fila entre pie">
        <div><s v-if="Number(x.porcentajedescuento) > 0" class="mini tenue">{{ dinero(x.preciototal) }}</s><strong class="precio">{{ dinero(x.preciocondescuento) }}</strong></div>
        <div class="der">
          <small class="tenue">{{ x.cupomaximo }} cupos</small>
          <span v-if="x.codigopromocional" class="chip oro mono">{{ x.codigopromocional }}</span>
          <small v-if="x.diasrestantes != null" class="tenue">{{ x.diasrestantes }} días restantes</small>
        </div>
      </div>
    </article>
  </div>
</template>

<style scoped>
.filtros { display: flex; align-items: center; gap: 14px; flex-wrap: wrap; margin-bottom: 16px; padding: 12px 14px; }
.selector { width: 300px; }
.selector select { padding-left: 32px; }
.rejilla-exp { display: grid; grid-template-columns: repeat(auto-fill, minmax(300px, 1fr)); gap: 16px; }
.exp { display: flex; flex-direction: column; gap: 7px; padding: 12px; }
.exp-img { position: relative; height: 120px; border-radius: 9px; overflow: hidden; margin-bottom: 4px; }
.exp-foto { width: 100%; height: 100%; }
.exp-chip { position: absolute; top: 8px; left: 8px; background: #fff; }
.exp-desc { position: absolute; top: 8px; right: 8px; }
.desc { font-size: 12.5px; color: var(--texto-2); display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden; }
.incluye { display: flex; flex-wrap: wrap; gap: 5px; }
.pie { margin-top: auto; padding-top: 8px; border-top: 1px solid var(--borde); align-items: flex-end; }
.precio { font-size: 18px; display: block; }
.der { display: flex; flex-direction: column; align-items: flex-end; gap: 3px; }
</style>
