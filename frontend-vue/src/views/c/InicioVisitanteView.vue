<script setup lang="ts">
// Inicio del visitante: su actividad, próximas credenciales y experiencias sugeridas (VA-C-03) · Autoría: Nadibeth Buiz
import { computed, onMounted, ref } from 'vue'
import { RouterLink } from 'vue-router'
import { http } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { dinero, fecha, fechaHora, fechaLarga, aFecha } from '@/lib/formato'
import Icono from '@/components/Icono.vue'
import Kpi from '@/components/Kpi.vue'
import MiniPaisaje from '@/components/MiniPaisaje.vue'

const perfil = ref<Record<string, any> | null>(null)
const credenciales = ref<Record<string, any>[]>([])
const sugeridas = ref<Record<string, any>[]>([])

onMounted(async () => {
  const id = sesion.usuario!.idUsuario
  const [p, c, s] = await Promise.allSettled([
    http.get(`/c/visitantes/${id}/perfil`), http.get(`/c/usuarios/${id}/credenciales`), http.get(`/c/usuarios/${id}/experiencias-sugeridas`)])
  if (p.status === 'fulfilled') perfil.value = p.value.data
  if (c.status === 'fulfilled') credenciales.value = c.value.data
  if (s.status === 'fulfilled') sugeridas.value = s.value.data
})

const proximas = computed(() => credenciales.value
  .filter((c) => c.estatus === 'emitido' && (aFecha(c.fechahoraprogramada)?.getTime() ?? 0) >= new Date().setHours(0, 0, 0, 0))
  .sort((a, b) => String(a.fechahoraprogramada).localeCompare(String(b.fechahoraprogramada))))
const act = computed(() => perfil.value?.actividad ?? {})
</script>

<template>
  <Teleport defer to="#acciones-barra">
    <RouterLink to="/c/credenciales" class="boton"><Icono nombre="credencial" :tam="15" />Comprar credencial</RouterLink>
  </Teleport>

  <section class="tarjeta bienvenida">
    <MiniPaisaje class="fondo" :variante="3" />
    <div class="texto">
      <small>{{ fechaLarga() }}</small>
      <h2>¿A dónde vamos hoy, {{ sesion.usuario?.nombre.split(' ')[0] }}?</h2>
      <p>Compra la entrada de un hito o reserva un servicio, busca un guía que hable tu idioma y aprovecha las experiencias vigentes.</p>
      <div class="fila envolver">
        <RouterLink to="/c/guias" class="boton oro"><Icono nombre="guias" :tam="15" />Buscar guías</RouterLink>
        <RouterLink to="/c/experiencias" class="boton secundario"><Icono nombre="experiencia" :tam="15" />Experiencias vigentes</RouterLink>
      </div>
    </div>
  </section>

  <div class="kpis">
    <Kpi icono="credencial" tono="azul" :valor="act.credenciales ?? '—'" etiqueta="Credenciales" />
    <Kpi icono="recorrido" tono="verde" :valor="act.recorridos ?? '—'" etiqueta="Recorridos" />
    <Kpi icono="visita" tono="naranja" :valor="act.visitas ?? '—'" etiqueta="Visitas" />
    <Kpi icono="estrella" tono="morado" :valor="act.evaluaciones ?? '—'" etiqueta="Evaluaciones" />
  </div>

  <div class="col-lateral">
    <section class="tarjeta">
      <div class="tarjeta-cab">
        <div><h2>Experiencias para tu recorrido en curso</h2><small>VA-C-03 · se sugieren según la ruta que estás recorriendo</small></div>
      </div>
      <p v-if="!sugeridas.length" class="vacio">No tienes un recorrido en curso. Cuando inicies uno, aquí verás las experiencias que aplican.</p>
      <article v-for="x in sugeridas" :key="x.titulo" class="sug">
        <MiniPaisaje class="sug-foto" :variante="String(x.titulo).length" />
        <div class="sug-txt">
          <strong>{{ x.titulo }}</strong>
          <small>{{ x.recorridoencurso }} · vence {{ fecha(x.fechavencimiento) }}</small>
        </div>
        <span v-if="Number(x.porcentajedescuento) > 0" class="chip naranja">−{{ Number(x.porcentajedescuento) }} %</span>
        <strong class="precio">{{ dinero(x.preciocondescuento ?? x.preciototal) }}</strong>
      </article>
    </section>

    <section class="tarjeta">
      <div class="tarjeta-cab">
        <div><h2>Próximas credenciales</h2><small>Canje único el día programado (RE-19)</small></div>
        <RouterLink to="/c/credenciales" class="mini">Ver todas</RouterLink>
      </div>
      <p v-if="!proximas.length" class="vacio">No tienes credenciales próximas.</p>
      <div v-for="c in proximas.slice(0, 5)" :key="c.codigocredencial" class="cred">
        <span class="cred-ico"><Icono :nombre="c.tipoobjeto === 'hito' ? 'hito' : 'servicios'" :tam="16" /></span>
        <div class="sug-txt">
          <strong>{{ c.objeto }}</strong>
          <small>{{ fechaHora(c.fechahoraprogramada) }} · {{ c.cantidadbeneficiarios }} benef.</small>
        </div>
        <span class="chip azul punto">Emitido</span>
      </div>
    </section>
  </div>
</template>

<style scoped>
.bienvenida { position: relative; overflow: hidden; padding: 0; margin-bottom: 16px; min-height: 170px; display: flex; }
.fondo { position: absolute; inset: 0; width: 100%; height: 100%; opacity: .95; }
.texto { position: relative; padding: 24px 26px; color: #fff; max-width: 620px; display: flex; flex-direction: column; gap: 8px;
  background: linear-gradient(90deg, rgba(15, 29, 77, .92), rgba(15, 29, 77, .55) 70%, transparent); }
.texto small { color: #f6c48f; font-weight: 600; }
.texto h2 { font-size: 22px; }
.texto p { color: #dde3f7; font-size: 13px; margin-bottom: 6px; }
.sug, .cred { display: flex; align-items: center; gap: 12px; padding: 10px 0; border-bottom: 1px solid #f0f2f6; }
.sug:last-child, .cred:last-child { border-bottom: 0; }
.sug-foto { width: 52px; height: 40px; border-radius: 8px; flex-shrink: 0; }
.sug-txt { flex: 1; min-width: 0; display: flex; flex-direction: column; }
.sug-txt small { color: var(--tenue); font-size: 11.5px; }
.precio { font-size: 14px; }
.cred-ico { width: 34px; height: 34px; border-radius: 9px; background: var(--primario-suave); color: var(--primario); display: grid; place-items: center; }
</style>
