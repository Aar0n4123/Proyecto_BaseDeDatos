<script setup lang="ts">
// M-06 · Creación de experiencia (ruta, guía, hitos y servicios) · Autoría: Nadibeth Buiz
// REQ-C-07 C: el comercio crea la experiencia con sus inclusiones; el guía la dirige (DIRIGE 1,1) o la
// origina sin comercio (PROMUEVE 0,1). Todo se guarda en una transacción y la base valida:
//   RE-08 vencimiento > activación (CHECK) · RD-07 cupo ≥ 1 · RD-08 descuento 0–100 (CHECK)
//   RE-05 al menos un hito o servicio (RR-C-04) · RE-09 cada hito es etapa de la ruta (RR-C-06)
import { computed, onMounted, reactive, ref, watch } from 'vue'
import { useRouter } from 'vue-router'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { avisar } from '@/stores/ui'
import { aFecha, dinero, fecha, isoFecha } from '@/lib/formato'
import Icono from '@/components/Icono.vue'
import Avatar from '@/components/Avatar.vue'
import MiniPaisaje from '@/components/MiniPaisaje.vue'

type Fila = Record<string, any>
const router = useRouter()
const esComercio = computed(() => sesion.usuario?.tipoActor === 'comercio')
const BORRADOR = computed(() => `rutasvenezuela.borrador-experiencia.${sesion.usuario?.idUsuario}`)

const hoy = new Date()
const en = (d: number) => { const x = new Date(hoy); x.setDate(x.getDate() + d); return isoFecha(x) }
const form = reactive({
  titulo: '', fechaActivacion: en(7), fechaVencimiento: en(97), descripcion: '',
  precioTotal: 45, cupoMaximo: 12, porcentajeDescuento: 10, conCodigo: false, codigoPromocional: '',
  ruta: '', guia: '', hitos: [] as string[], servicios: [] as string[],
})

const rutas = ref<Fila[]>([])
const detalleRuta = ref<Fila | null>(null)
const etapas = ref<Fila[]>([])
const guias = ref<Fila[]>([])
const servicios = ref<Fila[]>([])
const propio = ref<Fila | null>(null) // ficha del comercio o del guía conectado
const guardando = ref(false)

const claveRuta = (r: Fila) => `${r.nombreestado}|${r.nombremunicipio}|${r.nombreruta}`
const ruta = computed(() => rutas.value.find((r) => claveRuta(r) === form.ruta))
const claveHito = (e: Fila) => `${e.estadohito}|${e.municipiohito}|${e.parroquiahito}|${e.nombrehito}`

onMounted(async () => {
  try {
    const id = sesion.usuario!.idUsuario
    const [r, s, p] = await Promise.all([http.get('/c/rutas'), http.get(`/c/oferentes/${id}/servicios`), http.get(`/c/oferentes/${id}/panel`)])
    rutas.value = r.data
    servicios.value = s.data
    propio.value = p.data.ficha
    const guardado = localStorage.getItem(BORRADOR.value)
    if (guardado) { Object.assign(form, JSON.parse(guardado)); avisar('Se cargó tu borrador guardado.', 'info') }
    if (!form.ruta) {
      const preferida = rutas.value.find((x) => x.nombreruta === 'Mérida de los Caballeros') ?? rutas.value[0]
      if (preferida) form.ruta = claveRuta(preferida)
    }
  } catch (e) { avisar(mensajeError(e), 'error') }
})

watch(() => form.ruta, async (nueva, vieja) => {
  const r = ruta.value
  if (!r) return
  const p = { estado: r.nombreestado, municipio: r.nombremunicipio, ruta: r.nombreruta }
  const [e, g, d] = await Promise.all([http.get('/c/rutas/etapas', { params: p }), http.get('/c/rutas/guias', { params: p }), http.get('/c/rutas/detalle', { params: p })])
  etapas.value = e.data
  guias.value = g.data
  detalleRuta.value = d.data
  if (vieja) form.hitos = []
  if (!esComercio.value && propio.value) form.guia = `${propio.value.numerortn}|${propio.value.codigolicencia}`
  else if (!guias.value.some((x) => `${x.numerortn}|${x.codigolicencia}` === form.guia)) form.guia = guias.value[0] ? `${guias.value[0].numerortn}|${guias.value[0].codigolicencia}` : ''
})

const guiaSel = computed(() => guias.value.find((x) => `${x.numerortn}|${x.codigolicencia}` === form.guia)
  ?? (propio.value && !esComercio.value ? { guia: `${propio.value.nombres} ${propio.value.apellidos}`, numerortn: propio.value.numerortn, codigolicencia: propio.value.codigolicencia } : null))
const precioFinal = computed(() => form.precioTotal * (1 - (form.porcentajeDescuento || 0) / 100))
const vigencia = computed(() => {
  const a = aFecha(form.fechaActivacion), b = aFecha(form.fechaVencimiento), h = new Date(); h.setHours(0, 0, 0, 0)
  if (!a || !b) return 'próxima'
  return a > h ? 'próxima' : b < h ? 'vencida' : 'vigente'
})

const reglas = computed(() => [
  { cod: 'RE-08', texto: 'que el vencimiento sea posterior a la activación', ok: !!form.fechaVencimiento && form.fechaVencimiento > form.fechaActivacion },
  { cod: 'RD-07', texto: 'un cupo de al menos 1 persona', ok: form.cupoMaximo >= 1 },
  { cod: 'RD-08', texto: 'un descuento entre 0 y 100 %', ok: form.porcentajeDescuento >= 0 && form.porcentajeDescuento <= 100 },
  { cod: 'RE-05', texto: 'incluir al menos un hito o servicio', ok: form.hitos.length + form.servicios.length > 0 },
  { cod: 'RE-09', texto: 'que cada hito incluido sea etapa de la ruta', ok: form.hitos.every((h) => etapas.value.some((e) => e.nombrehito && claveHito(e) === h)) },
])
const listo = computed(() => reglas.value.every((r) => r.ok) && !!form.titulo.trim() && !!form.guia && !!ruta.value && form.precioTotal >= 0)

function guardarBorrador() {
  try { localStorage.setItem(BORRADOR.value, JSON.stringify(form)); avisar('Borrador guardado en este equipo.', 'info') } catch { avisar('No se pudo guardar el borrador.', 'error') }
}
async function crear() {
  const r = ruta.value!, [rtn, lic] = form.guia.split('|')
  guardando.value = true
  try {
    const { data } = await http.post('/c/experiencias', {
      titulo: form.titulo, fechaActivacion: form.fechaActivacion, fechaVencimiento: form.fechaVencimiento, descripcion: form.descripcion || form.titulo,
      precioTotal: form.precioTotal, cupoMaximo: form.cupoMaximo, porcentajeDescuento: form.porcentajeDescuento,
      codigoPromocional: form.conCodigo ? form.codigoPromocional : null,
      rifComercio: esComercio.value ? sesion.usuario!.identificador : null, numeroRTN: rtn, codigoLicencia: lic,
      estadoRuta: r.nombreestado, municipioRuta: r.nombremunicipio, nombreRuta: r.nombreruta,
      hitos: form.hitos.map((h) => { const [estado, municipio, parroquia, nombre] = h.split('|'); return { estado, municipio, parroquia, nombre } }),
      servicios: form.servicios,
    })
    localStorage.removeItem(BORRADOR.value)
    avisar(data.mensaje)
    router.push('/c/experiencias')
  } catch (e) { avisar(mensajeError(e), 'error', 8000) } finally { guardando.value = false }
}
</script>

<template>
  <Teleport defer to="#acciones-barra">
    <RouterLink to="/c/experiencias" class="boton secundario">Cancelar</RouterLink>
  </Teleport>

  <div class="tres">
    <!-- Columna 1 -->
    <section class="tarjeta pila">
      <h2 class="paso"><span>1</span>Datos generales</h2>
      <div class="campo"><label>Título <span class="req">*</span></label><input v-model="form.titulo" maxlength="100" placeholder="Amanecer en el páramo" /></div>
      <div class="fila-campos">
        <div class="campo"><label>Fecha de activación <span class="req">*</span></label><input v-model="form.fechaActivacion" type="date" /></div>
        <div class="campo"><label>Fecha de vencimiento <span class="req">*</span></label><input v-model="form.fechaVencimiento" type="date" :min="form.fechaActivacion" /><span class="ayuda">Posterior a la activación (RE-08).</span></div>
      </div>
      <div class="campo"><label>Descripción</label><textarea v-model="form.descripcion" placeholder="Salida al alba hacia el páramo, con desayuno andino y chocolate caliente." /></div>

      <h2 class="paso"><span>2</span>Condiciones</h2>
      <div class="fila-campos">
        <div class="campo"><label>Precio total (USD) <span class="req">*</span></label><input v-model.number="form.precioTotal" type="number" min="0" step="0.01" /></div>
        <div class="campo"><label>Cupo máximo <span class="req">*</span></label><input v-model.number="form.cupoMaximo" type="number" min="1" /><span class="ayuda">Al menos 1 (RD-07).</span></div>
      </div>
      <div class="fila-campos">
        <div class="campo"><label>Descuento (%)</label><input v-model.number="form.porcentajeDescuento" type="number" min="0" max="100" step="0.5" /><span class="ayuda">Entre 0 y 100 (RD-08).</span></div>
        <div class="campo"><label>Código promocional</label>
          <label class="interruptor"><input v-model="form.conCodigo" type="checkbox" /><span class="pista" />Requerido</label>
        </div>
      </div>
      <div v-if="form.conCodigo" class="campo"><label>Código</label>
        <div class="con-icono"><Icono nombre="tag" :tam="14" class="ico-izq" /><input v-model="form.codigoPromocional" maxlength="20" class="mono" placeholder="PARAMO10" /></div>
        <span class="ayuda">Opcional; solo si la promoción lo requiere.</span>
      </div>
    </section>

    <!-- Columna 2 -->
    <section class="tarjeta pila">
      <h2 class="paso"><span>3</span>Ruta, guía y comercio</h2>
      <div class="campo"><label>Ruta sobre la que transcurre <span class="req">*</span></label>
        <div class="con-icono"><Icono nombre="ruta" :tam="14" class="ico-izq" />
          <select v-model="form.ruta"><option v-for="r in rutas" :key="claveRuta(r)" :value="claveRuta(r)">{{ r.nombreruta }}</option></select>
        </div>
        <span v-if="detalleRuta" class="ayuda">{{ detalleRuta.nombremunicipio }}, {{ detalleRuta.nombreestado }} · ruta {{ detalleRuta.tipo }} con {{ detalleRuta.etapas }} etapas.</span>
      </div>
      <div class="campo"><label>Guía que la dirige <span class="req">*</span></label>
        <div v-if="esComercio" class="con-icono guia-sel">
          <Avatar :nombre="guiaSel?.guia" :tam="22" class="ico-izq av" />
          <select v-model="form.guia"><option v-for="g in guias" :key="g.numerortn" :value="`${g.numerortn}|${g.codigolicencia}`">{{ g.guia }}</option></select>
        </div>
        <div v-else class="con-icono"><input :value="guiaSel?.guia + ' (tú)'" disabled /><Icono nombre="candado" :tam="14" class="ico-der" /></div>
        <span class="ayuda">{{ esComercio && !guias.length ? 'Esta ruta no tiene guías adscritos: elige otra ruta.' : 'DIRIGE (1,1): exactamente un guía (adscrito a la ruta).' }}</span>
      </div>
      <div class="campo"><label>Comercio que la promueve</label>
        <div class="con-icono"><input :value="esComercio ? propio?.razonsocial : 'Sin comercio: la origina el guía'" disabled /><Icono nombre="candado" :tam="14" class="ico-der" /></div>
        <span class="ayuda">Opcional: si la origina un guía, no hay comercio (PROMUEVE 0,1).</span>
      </div>

      <h2 class="paso"><span>4</span>Qué incluye</h2>
      <p class="sub-etq">Hitos de la ruta (etapas)</p>
      <label v-for="e in etapas" :key="e.numeroorden" class="incluye" :class="{ off: !e.nombrehito, on: e.nombrehito && form.hitos.includes(claveHito(e)) }">
        <input v-model="form.hitos" type="checkbox" :value="claveHito(e)" :disabled="!e.nombrehito" />
        <div><strong>Etapa {{ e.numeroorden }} · {{ e.nombrehito ?? e.nombreparada ?? e.codigoparada }}</strong>
          <small v-if="!e.nombrehito">Es una parada, no un hito (RE-09).</small></div>
      </label>
      <p v-if="!etapas.length" class="mini tenue">Esta ruta no tiene etapas registradas.</p>
      <p class="sub-etq">Servicios</p>
      <label v-for="s in servicios" :key="s.codigoservicio" class="incluye" :class="{ on: form.servicios.includes(s.codigoservicio) }">
        <input v-model="form.servicios" type="checkbox" :value="s.codigoservicio" />
        <div><strong>{{ s.nombreservicio }} · {{ s.codigoservicio }} · {{ dinero(s.precio, 0) }}</strong></div>
      </label>
      <p v-if="!servicios.length" class="mini tenue">No tienes servicios publicados.</p>
    </section>

    <!-- Columna 3 -->
    <aside class="pila lateral">
      <section class="tarjeta vista">
        <div class="vista-img">
          <MiniPaisaje class="vista-foto" :variante="2" />
          <span class="chip punto vista-chip" :class="vigencia === 'vigente' ? 'verde' : vigencia === 'próxima' ? 'azul' : ''">{{ vigencia === 'próxima' ? 'Programada' : vigencia === 'vigente' ? 'Vigente' : 'Vencida' }}</span>
          <span v-if="form.porcentajeDescuento > 0" class="chip naranja vista-desc">−{{ form.porcentajeDescuento }} %</span>
        </div>
        <h3>{{ form.titulo || 'Título de la experiencia' }}</h3>
        <small class="tenue">{{ ruta?.nombreruta }} · {{ fecha(form.fechaActivacion) }} → {{ fecha(form.fechaVencimiento) }}</small>
        <div class="fila mini"><Avatar :nombre="guiaSel?.guia" :tam="18" />Dirige {{ guiaSel?.guia ?? '—' }}</div>
        <div class="fila entre">
          <div><s v-if="form.porcentajeDescuento > 0" class="mini tenue">{{ dinero(form.precioTotal) }}</s><strong class="precio">{{ dinero(precioFinal) }}</strong></div>
          <small class="tenue">{{ form.cupoMaximo }} cupos · {{ form.hitos.length }} hitos · {{ form.servicios.length }} servicios</small>
        </div>
      </section>
      <section v-if="reglas.some((r) => !r.ok)" class="tarjeta">
        <h3>Para crear la experiencia falta</h3>
        <ul class="reglas">
          <li v-for="r in reglas.filter((x) => !x.ok)" :key="r.cod">
            <span><Icono nombre="x" :tam="11" :grosor="3" /></span>{{ r.texto }}
          </li>
        </ul>
      </section>
      <div class="fila">
        <button class="boton secundario" @click="guardarBorrador"><Icono nombre="borrador" :tam="14" />Guardar borrador</button>
        <button class="boton derecha" :disabled="!listo || guardando" @click="crear">{{ guardando ? 'Creando…' : 'Crear experiencia' }}</button>
      </div>
    </aside>
  </div>
</template>

<style scoped>
.tres { display: grid; grid-template-columns: minmax(0, 1fr) minmax(0, 1fr) 300px; gap: 16px; align-items: start; }
@media (max-width: 1250px) { .tres { grid-template-columns: 1fr 1fr; } .lateral { grid-column: 1 / -1; } }
.paso { display: flex; align-items: center; gap: 8px; font-size: 14px; }
.paso span { width: 22px; height: 22px; border-radius: 50%; background: var(--primario-suave); color: var(--primario); display: grid; place-items: center; font-size: 11.5px; }
.paso:not(:first-child) { margin-top: 8px; }
.sub-etq { font-size: 10.5px; letter-spacing: .08em; text-transform: uppercase; color: var(--tenue); font-weight: 700; }
.incluye { display: flex; align-items: flex-start; gap: 10px; padding: 9px 10px; border: 1px solid var(--borde); border-radius: 9px; cursor: pointer; font-size: 12.5px; }
.incluye.on { border-color: #b9c6ef; background: #f5f8ff; }
.incluye.off { opacity: .55; cursor: not-allowed; background: #fafafa; }
.incluye input { margin-top: 2px; accent-color: var(--primario); width: 15px; height: 15px; }
.incluye small { display: block; color: var(--tenue); font-size: 11px; }
.guia-sel select { padding-left: 38px; }
.av { left: 8px !important; }
.vista { padding: 12px; display: flex; flex-direction: column; gap: 6px; }
.vista-img { position: relative; height: 120px; border-radius: 9px; overflow: hidden; margin-bottom: 4px; }
.vista-foto { width: 100%; height: 100%; }
.vista-chip { position: absolute; top: 8px; left: 8px; background: #fff; }
.vista-desc { position: absolute; top: 8px; left: 100px; }
.precio { font-size: 20px; display: block; }
.reglas { list-style: none; padding: 0; margin: 10px 0 0; display: flex; flex-direction: column; gap: 7px; font-size: 12px; color: var(--tenue); }
.reglas li { display: flex; align-items: center; gap: 7px; }
.reglas li > span { width: 16px; height: 16px; border-radius: 50%; display: grid; place-items: center; color: #fff; background: #dc2626; flex-shrink: 0; }
.reglas li.ok > span { background: #16a34a; }
.reglas li.ok { color: var(--texto-2); }
.reglas b { color: var(--texto); }
</style>
