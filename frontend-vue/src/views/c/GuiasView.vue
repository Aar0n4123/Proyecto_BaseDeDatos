<script setup lang="ts">
// M-04 · Guías para tu ruta: idiomas, especialidades, zona y rutas adscritas · Autoría: Nadibeth Buiz
// Representa REQ-C-03 (R ficha del guía) y VA-C-02 (buscador por idioma, especialidad y zona).
// El orden lo decide la base (fn_vac02_buscar_guias): primero quien habla tu idioma nativo,
// luego especialidad, años de trayectoria y tarifa.
import { computed, onMounted, ref, watch } from 'vue'
import { useRouter } from 'vue-router'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { ui, avisar } from '@/stores/ui'
import { capital, dinero } from '@/lib/formato'
import Icono from '@/components/Icono.vue'
import Avatar from '@/components/Avatar.vue'
import MiniPaisaje from '@/components/MiniPaisaje.vue'

type Fila = Record<string, any>
const router = useRouter()
const rutas = ref<Fila[]>([])
const rutaSel = ref('')
const detalleRuta = ref<Fila | null>(null)
const idiomas = ref<string[]>([])
const especialidades = ref<string[]>([])
const idioma = ref('español')
const especialidad = ref('')
const tarifaMax = ref(40)
const pestana = ref<'todos' | 'adscritos' | 'municipio'>('todos')
const guias = ref<Fila[]>([])
const cargando = ref(false)
const elegido = ref<Fila | null>(null)
const ficha = ref<Fila | null>(null)

const clave = (r: Fila) => `${r.nombreestado}|${r.nombremunicipio}|${r.nombreruta}`
const ruta = computed(() => rutas.value.find((r) => clave(r) === rutaSel.value))

onMounted(async () => {
  try {
    const [r, c, p] = await Promise.all([http.get('/c/rutas'), http.get('/publico/catalogos'), http.get(`/c/visitantes/${sesion.usuario!.idUsuario}/perfil`)])
    rutas.value = r.data
    idiomas.value = c.data.idiomas
    especialidades.value = c.data.especialidades
    idioma.value = p.data.idiomanativo ?? 'español'
    const preferida = rutas.value.find((x) => x.nombreruta === 'Mérida de los Caballeros') ?? rutas.value[0]
    if (preferida) rutaSel.value = clave(preferida)
  } catch (e) { avisar(mensajeError(e), 'error') }
})

async function buscar() {
  const r = ruta.value
  if (!r) return
  cargando.value = true
  const p = { estado: r.nombreestado, municipio: r.nombremunicipio, ruta: r.nombreruta }
  try {
    const [g, d] = await Promise.all([
      http.get('/c/guias/para-ruta', { params: { ...p, idioma: idioma.value, especialidad: especialidad.value || undefined } }),
      http.get('/c/rutas/detalle', { params: p })])
    guias.value = g.data
    detalleRuta.value = d.data
    elegir(visibles.value[0] ?? null)
  } catch (e) { avisar(mensajeError(e), 'error') } finally { cargando.value = false }
}
watch([rutaSel, idioma, especialidad], buscar)

const visibles = computed(() => {
  const q = ui.busqueda.trim().toLowerCase()
  return guias.value.filter((g) =>
    Number(g.tarifahoraria) <= tarifaMax.value &&
    (pestana.value === 'todos' || (pestana.value === 'adscritos' ? g.vinculo === 'adscrito a la ruta' : g.vinculo !== 'adscrito a la ruta')) &&
    (!q || `${g.guia} ${g.idiomas} ${g.especialidades}`.toLowerCase().includes(q)))
})
const cuenta = (p: string) => guias.value.filter((g) => p === 'todos' || (p === 'adscritos' ? g.vinculo === 'adscrito a la ruta' : g.vinculo !== 'adscrito a la ruta')).length

async function elegir(g: Fila | null) {
  elegido.value = g
  ficha.value = null
  if (!g) return
  try { ficha.value = (await http.get(`/c/guias/${encodeURIComponent(g.numerortn)}/${encodeURIComponent(g.codigolicencia)}/ficha`)).data } catch { ficha.value = null }
}
const lista = (s: unknown) => String(s ?? '').split(',').map((x) => x.trim()).filter(Boolean)
const horas = (m: unknown) => { const n = Number(m ?? 0); return n >= 60 ? `${Math.floor(n / 60)} h ${n % 60 ? (n % 60) + ' min' : ''}`.trim() : `${n} min` }
function reservar() {
  const s = ficha.value?.servicios?.[0]
  if (s) router.push({ path: '/c/credenciales', query: { servicio: s.codigoservicio } })
}
</script>

<template>
  <section v-if="ruta" class="tarjeta ruta-sel">
    <MiniPaisaje class="ruta-foto" :variante="2" />
    <div class="ruta-txt">
      <small class="antet">Ruta seleccionada</small>
      <select v-model="rutaSel" class="selector-ruta" aria-label="Cambiar de ruta">
        <option v-for="r in rutas" :key="clave(r)" :value="clave(r)">{{ r.nombreruta }}</option>
      </select>
      <small v-if="detalleRuta" class="tenue">{{ detalleRuta.nombremunicipio }} · {{ detalleRuta.nombreestado }} · {{ detalleRuta.categorias ?? 'Sin categoría' }} ·
        Ruta {{ detalleRuta.tipo }} · {{ detalleRuta.etapas }} etapas · {{ horas(detalleRuta.minutostotales) }}</small>
    </div>
    <div class="filtros-guia">
      <div class="fila envolver">
        <label class="chip-filtro activo"><Icono nombre="idioma" :tam="13" />Idioma:
          <select v-model="idioma"><option v-for="i in idiomas" :key="i" :value="i">{{ capital(i) }}</option></select>
        </label>
        <label class="chip-filtro"><Icono nombre="filtro" :tam="13" />Especialidad:
          <select v-model="especialidad"><option value="">todas</option><option v-for="e in especialidades" :key="e" :value="e">{{ e }}</option></select>
        </label>
        <label class="chip-filtro">Tarifa: hasta {{ dinero(tarifaMax, 0) }}
          <input v-model.number="tarifaMax" type="range" min="10" max="60" step="5" aria-label="Tarifa máxima por hora" />
        </label>
      </div>
      <small class="tenue">Orden: primero tu idioma nativo, luego especialidad, años de trayectoria y tarifa (VA-C-02).</small>
    </div>
  </section>

  <div class="col-lateral guias">
    <section>
      <div class="fila entre cab-lista">
        <strong>{{ visibles.length }} guías disponibles</strong>
        <div class="segmento">
          <button :class="{ activo: pestana === 'todos' }" @click="pestana = 'todos'">Todos ({{ cuenta('todos') }})</button>
          <button :class="{ activo: pestana === 'adscritos' }" @click="pestana = 'adscritos'">Adscritos ({{ cuenta('adscritos') }})</button>
          <button :class="{ activo: pestana === 'municipio' }" @click="pestana = 'municipio'">Del municipio ({{ cuenta('municipio') }})</button>
        </div>
      </div>
      <p v-if="cargando" class="cargando">Buscando guías…</p>
      <p v-else-if="!visibles.length" class="tarjeta vacio">No hay guías con esos filtros para esta ruta.</p>
      <button v-for="g in visibles" :key="g.numerortn + g.codigolicencia" class="tarjeta guia" :class="{ activo: elegido?.numerortn === g.numerortn }" @click="elegir(g)">
        <Avatar :nombre="g.guia" :tam="40" />
        <div class="guia-txt">
          <div class="fila envolver">
            <strong>{{ g.guia }}</strong>
            <span v-if="g.hablasuidioma" class="chip verde mini-chip"><Icono nombre="check" :tam="11" />Habla tu idioma</span>
          </div>
          <small>{{ g.numerortn }} · {{ g.codigolicencia }} · {{ g.especialidades }}</small>
          <div class="fila envolver chips-guia">
            <span v-for="i in lista(g.idiomas)" :key="i" class="chip" :class="i === idioma ? 'verde' : ''">{{ capital(i) }}</span>
            <span class="chip borde derecha">{{ g.vinculo === 'adscrito a la ruta' ? 'Adscrito a la ruta' : 'Asignado a ' + g.municipiozona }}</span>
            <span class="mini tenue">{{ g.aniostrayectoria }} años</span>
          </div>
        </div>
        <div class="guia-precio">
          <strong>{{ dinero(g.tarifahoraria, 0) }} / h</strong>
          <span v-if="g.calificacionpromedio" class="estrellas"><Icono nombre="estrella" :tam="12" />{{ Number(g.calificacionpromedio).toFixed(1).replace('.', ',') }}</span>
          <span v-else class="mini tenue">sin evaluar</span>
        </div>
      </button>
    </section>

    <section v-if="elegido" class="tarjeta detalle">
      <div class="fila det-cab">
        <Avatar :nombre="elegido.guia" :tam="52" />
        <div>
          <h2>{{ elegido.guia }}</h2>
          <div class="fila envolver">
            <span class="chip verde punto">{{ elegido.acreditacion }}</span>
            <span class="chip borde mono">{{ elegido.numerortn }} · {{ elegido.codigolicencia }}</span>
          </div>
        </div>
      </div>
      <div class="stats">
        <div><strong>{{ elegido.aniostrayectoria }} años</strong><small>Trayectoria</small></div>
        <div><strong>{{ dinero(elegido.tarifahoraria, 0) }} / h</strong><small>Tarifa horaria</small></div>
        <div><strong>{{ elegido.calificacionpromedio ? Number(elegido.calificacionpromedio).toFixed(1).replace('.', ',') + ' ★' : '—' }}</strong><small>Calificación</small></div>
        <div><strong>{{ elegido.experienciastotales ?? 0 }}</strong><small>Experiencias</small></div>
      </div>
      <div class="det-cols">
        <div class="pila">
          <div><p class="etq">Idiomas</p><div class="fila envolver"><span v-for="i in (ficha?.idiomas ?? lista(elegido.idiomas))" :key="i" class="chip" :class="i === idioma ? 'verde' : ''">{{ capital(i) }}</span></div></div>
          <div><p class="etq">Especialidades</p><div class="fila envolver"><span v-for="e in (ficha?.especialidades ?? lista(elegido.especialidades))" :key="e" class="chip borde"><Icono nombre="montana" :tam="12" />{{ e }}</span></div></div>
          <div><p class="etq">Zona asignada</p><p class="peq"><Icono nombre="ubicacion" :tam="14" class="rojo-ico" /> Municipio {{ elegido.municipiozona }} · {{ elegido.estadozona }}</p></div>
        </div>
        <div class="pila">
          <div>
            <p class="etq">Rutas a las que está adscrito</p>
            <div v-for="r in ficha?.rutas ?? []" :key="r.nombreruta" class="mini-fila"><Icono nombre="ruta" :tam="14" /><div><b>{{ r.nombreruta }}</b><small>{{ r.municipioruta }} · {{ r.estadoruta }}</small></div><span class="chip azul">Fija</span></div>
            <p v-if="ficha && !ficha.rutas.length" class="mini tenue">Sin rutas adscritas.</p>
          </div>
          <div>
            <p class="etq">Servicios que ofrece</p>
            <div v-for="s in ficha?.servicios ?? []" :key="s.codigoservicio" class="mini-fila"><Icono nombre="servicios" :tam="14" /><div><b>{{ s.nombreservicio }}</b><small>{{ s.codigoservicio }}</small></div><strong>{{ dinero(s.precio, 0) }}</strong></div>
            <p v-if="ficha && !ficha.servicios.length" class="mini tenue">No publica servicios.</p>
          </div>
        </div>
      </div>
      <div class="fila det-pie">
        <RouterLink :to="{ path: '/c/experiencias', query: { guia: elegido.guia } }" class="boton secundario"><Icono nombre="experiencia" :tam="15" />Ver sus experiencias</RouterLink>
        <button class="boton" :disabled="!ficha?.servicios?.length" :title="ficha?.servicios?.length ? '' : 'Este guía no publica servicios reservables'" @click="reservar">
          Reservar con este guía <Icono nombre="flecha-der" :tam="15" />
        </button>
      </div>
    </section>
  </div>
</template>

<style scoped>
.ruta-sel { display: flex; align-items: center; gap: 16px; margin-bottom: 16px; flex-wrap: wrap; }
.ruta-foto { width: 120px; height: 66px; border-radius: 10px; }
.ruta-txt { display: flex; flex-direction: column; gap: 2px; min-width: 260px; flex: 1; }
.antet { color: #c97a12; font-weight: 700; font-size: 10.5px; letter-spacing: .1em; text-transform: uppercase; }
.selector-ruta { font-size: 17px; font-weight: 700; border: 0; background: transparent; padding: 0; cursor: pointer; max-width: 100%; color: var(--texto); }
.filtros-guia { display: flex; flex-direction: column; gap: 6px; align-items: flex-end; }
.chip-filtro { display: inline-flex; align-items: center; gap: 6px; border: 1px solid var(--borde-fuerte); border-radius: 999px; padding: 4px 10px; font-size: 12px; font-weight: 600; background: #fff; }
.chip-filtro.activo { background: var(--primario); color: #fff; border-color: var(--primario); }
.chip-filtro select { border: 0; background: transparent; font-weight: 600; font-size: 12px; cursor: pointer; color: inherit; }
.chip-filtro.activo select option { color: var(--texto); }
.chip-filtro input[type=range] { width: 80px; accent-color: var(--primario); }
.cab-lista { margin-bottom: 10px; }
.guia { width: 100%; display: flex; gap: 12px; align-items: flex-start; text-align: left; cursor: pointer; margin-bottom: 10px; padding: 14px; font: inherit; transition: border-color .15s, box-shadow .15s; }
.guia:hover { border-color: #b7c4ea; }
.guia.activo { border-color: var(--primario); box-shadow: 0 0 0 3px rgba(30, 58, 138, .1); background: #f8faff; }
.guia-txt { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 3px; }
.guia-txt small { color: var(--tenue); font-size: 11.5px; }
.mini-chip { font-size: 10.5px; padding: 1px 7px; }
.chips-guia { margin-top: 4px; gap: 6px; }
.guia-precio { display: flex; flex-direction: column; align-items: flex-end; gap: 3px; white-space: nowrap; }
.estrellas { display: inline-flex; align-items: center; gap: 3px; color: #b07a00; font-weight: 700; font-size: 12px; }
.estrellas :deep(svg) { fill: #f2b705; stroke: #e0a400; }
.detalle { position: sticky; top: 84px; }
.det-cab { gap: 14px; margin-bottom: 14px; align-items: center; }
.det-cab h2 { font-size: 17px; margin-bottom: 5px; }
.stats { display: grid; grid-template-columns: repeat(4, 1fr); border: 1px solid var(--borde); border-radius: 10px; margin-bottom: 14px; }
.stats div { padding: 10px 12px; border-right: 1px solid var(--borde); }
.stats div:last-child { border-right: 0; }
.stats strong { display: block; font-size: 15px; }
.stats small { color: var(--tenue); font-size: 11px; }
.det-cols { display: grid; grid-template-columns: 1fr 1fr; gap: 16px; }
.etq { margin-bottom: 6px; }
.mini-fila { display: flex; align-items: center; gap: 9px; padding: 7px 9px; border: 1px solid var(--borde); border-radius: 8px; margin-bottom: 6px; font-size: 12px; }
.mini-fila div { flex: 1; display: flex; flex-direction: column; min-width: 0; }
.mini-fila small { color: var(--tenue); font-size: 11px; }
.rojo-ico { color: var(--rojo); }
.det-pie { justify-content: flex-end; margin-top: 16px; padding-top: 14px; border-top: 1px solid var(--borde); }
@media (max-width: 1250px) { .det-cols { grid-template-columns: 1fr; } }
</style>
