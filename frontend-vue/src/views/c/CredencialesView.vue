<script setup lang="ts">
// M-07 · Compra y listado de credenciales del visitante · Autoría: Nadibeth Buiz
// REQ-C-08: C (emitir), R (listar las propias) y U (cancelar). La base calcula el monto, asigna el
// validador (RR-C-02) y comprueba que la hora caiga en el horario del hito o del comercio (RE-19).
// Cada credencial lleva su código QR real (lib/qr.ts), que el validador escanea en M-08.
import { computed, onMounted, ref, watch } from 'vue'
import { useRoute } from 'vue-router'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { ui, avisar } from '@/stores/ui'
import { DIAS, DIAS_CORTOS, aFecha, dinero, fecha, fechaCorta, hora, isoFechaHora } from '@/lib/formato'
import Icono from '@/components/Icono.vue'
import MiniPaisaje from '@/components/MiniPaisaje.vue'
import QrCodigo from '@/components/QrCodigo.vue'

type Fila = Record<string, any>
const route = useRoute()

// ---------------- Catálogos de compra
const modo = ref<'hito' | 'servicio'>('hito')
const hitos = ref<Fila[]>([])
const servicios = ref<Fila[]>([])
const hitoSel = ref('')
const servicioSel = ref('')
const claveHito = (h: Fila) => `${h.nombreestado}|${h.nombremunicipio}|${h.nombreparroquia}|${h.nombrehito}`
const hito = computed(() => hitos.value.find((h) => claveHito(h) === hitoSel.value))
const servicio = computed(() => servicios.value.find((s) => s.codigoservicio === servicioSel.value))

// ---------------- Fecha, hora y beneficiarios
const hoy = new Date(); hoy.setHours(0, 0, 0, 0)
const dias = Array.from({ length: 6 }, (_, i) => { const d = new Date(hoy); d.setDate(d.getDate() + i); return d })
const diaSel = ref(0)
const horaSel = ref('')
const beneficiarios = ref(1)

function horarioDe(d: Date): { abre: string; cierra: string } | null {
  if (modo.value === 'hito') {
    const lista: { dia: string; abre: string; cierra: string }[] = JSON.parse(hito.value?.horariodias ?? '[]')
    return lista.find((x) => x.dia === DIAS[d.getDay()]) ?? null
  }
  if (!servicio.value) return null
  return { abre: servicio.value.horaapertura ?? '08:00', cierra: servicio.value.horacierre ?? '17:00' }
}
const franjas = computed(() => {
  const h = horarioDe(dias[diaSel.value]!)
  if (!h) return []
  const [ha] = h.abre.split(':').map(Number), [hc, mc] = h.cierra.split(':').map(Number)
  const salida: { t: string; ok: boolean }[] = []
  for (let x = ha!; x < hc! || (x === hc && mc! > 0); x++) {
    if (x === hc) break
    const t = `${String(x).padStart(2, '0')}:00`
    const momento = new Date(dias[diaSel.value]!); momento.setHours(x, 0, 0, 0)
    salida.push({ t, ok: momento.getTime() > Date.now() + 15 * 60000 })
  }
  return salida
})
watch([modo, hitoSel, servicioSel, diaSel], () => {
  if (!horarioDe(dias[diaSel.value]!)) {
    const i = dias.findIndex((d) => horarioDe(d))
    if (i >= 0) diaSel.value = i
  }
  if (!franjas.value.some((f) => f.ok)) {
    const i = dias.findIndex((d, k) => k > diaSel.value && horarioDe(d))
    if (i >= 0) { diaSel.value = i; return }
  }
  const primera = franjas.value.find((f) => f.ok)
  horaSel.value = primera?.t ?? ''
})
const tarifa = computed(() => Number(modo.value === 'hito' ? hito.value?.tarifaporpersona ?? 0 : servicio.value?.precio ?? 0))
const total = computed(() => tarifa.value * beneficiarios.value)
const puedePagar = computed(() => (modo.value === 'hito' ? !!hito.value : !!servicio.value) && !!horaSel.value)

// ---------------- Mis credenciales
const credenciales = ref<Fila[]>([])
const pestana = ref<'proximas' | 'historial'>('proximas')
const elegida = ref<Fila | null>(null)
const emitiendo = ref(false)

async function cargarCredenciales(seleccionar?: string) {
  credenciales.value = (await http.get(`/c/usuarios/${sesion.usuario!.idUsuario}/credenciales`)).data
  const objetivo = seleccionar ? credenciales.value.find((c) => c.codigocredencial === seleccionar) : null
  elegida.value = objetivo ?? proximas.value[0] ?? historial.value[0] ?? null
}
const esProxima = (c: Fila) => c.estatus === 'emitido' && (aFecha(c.fechahoraprogramada)?.getTime() ?? 0) >= hoy.getTime()
const filtro = (c: Fila) => { const q = ui.busqueda.trim().toLowerCase(); return !q || `${c.objeto} ${c.codigocredencial}`.toLowerCase().includes(q) }
const proximas = computed(() => credenciales.value.filter((c) => esProxima(c) && filtro(c)).sort((a, b) => String(a.fechahoraprogramada).localeCompare(String(b.fechahoraprogramada))))
const historial = computed(() => credenciales.value.filter((c) => !esProxima(c) && filtro(c)))
const lista = computed(() => (pestana.value === 'proximas' ? proximas.value : historial.value))

onMounted(async () => {
  try {
    const [h, s] = await Promise.all([http.get('/c/hitos-con-entrada'), http.get('/c/servicios-reservables')])
    hitos.value = h.data
    servicios.value = s.data
    const pedido = route.query.servicio ? String(route.query.servicio) : ''
    if (pedido && servicios.value.some((x) => x.codigoservicio === pedido)) { modo.value = 'servicio'; servicioSel.value = pedido }
    else {
      const casa = hitos.value.find((x) => x.nombrehito === 'Casa Natal del Libertador') ?? hitos.value[0]
      if (casa) hitoSel.value = claveHito(casa)
      if (servicios.value[0]) servicioSel.value = servicios.value[0].codigoservicio
    }
    await cargarCredenciales()
  } catch (e) { avisar(mensajeError(e), 'error') }
})

async function pagar() {
  emitiendo.value = true
  try {
    const [hh, mm] = horaSel.value.split(':').map(Number)
    const momento = new Date(dias[diaSel.value]!); momento.setHours(hh!, mm!, 0, 0)
    const h = hito.value
    const cuerpo = {
      idUsuario: sesion.usuario!.idUsuario, fechaHora: isoFechaHora(momento), beneficiarios: beneficiarios.value,
      hito: modo.value === 'hito' && h ? { estado: h.nombreestado, municipio: h.nombremunicipio, parroquia: h.nombreparroquia, nombre: h.nombrehito } : null,
      codigoServicio: modo.value === 'servicio' ? servicioSel.value : null,
    }
    const { data } = await http.post('/c/credenciales', cuerpo)
    avisar(`Credencial ${data.codigocredencial} emitida · ${dinero(data.montoabonado)}`)
    pestana.value = 'proximas'
    await cargarCredenciales(data.codigocredencial)
  } catch (e) { avisar(mensajeError(e), 'error', 7000) } finally { emitiendo.value = false }
}

async function cancelar(c: Fila) {
  if (!confirm(`¿Cancelar la credencial ${c.codigocredencial}? No se puede deshacer.`)) return
  try {
    const { data } = await http.post(`/c/credenciales/${c.codigocredencial}/cancelar`)
    avisar(data.mensaje)
    await cargarCredenciales(c.codigocredencial)
  } catch (e) { avisar(mensajeError(e), 'error', 6500) }
}

const TONO: Record<string, string> = { emitido: 'azul', canjeado: 'verde', cancelado: '', vencido: 'rojo' }
const ESTATUS: Record<string, string> = { emitido: 'Emitido', canjeado: 'Canjeado', cancelado: 'Cancelado', vencido: 'Vencido' }
const diaCorto = (v: unknown) => { const f = aFecha(v); return f ? DIAS_CORTOS[f.getDay()] : '' }
const ubicacion = (c: Fila) => (c.tipoobjeto === 'hito' ? `${c.parroquiahito} · ${c.municipiohito} · ${c.estadohito}` : `Servicio ${c.codigoservicio}`)
</script>

<template>
  <!-- ================= Compra ================= -->
  <section class="tarjeta compra">
    <div class="tarjeta-cab">
      <h2>Comprar una credencial</h2>
      <div class="fila envolver">
        <div class="segmento">
          <button :class="{ activo: modo === 'hito' }" @click="modo = 'hito'">Hito</button>
          <button :class="{ activo: modo === 'servicio' }" @click="modo = 'servicio'">Servicio</button>
        </div>
        <div class="selector-obj">
          <MiniPaisaje class="obj-foto" :variante="modo === 'hito' ? 4 : 1" />
          <select v-if="modo === 'hito'" v-model="hitoSel" aria-label="Hito">
            <option v-for="h in hitos" :key="claveHito(h)" :value="claveHito(h)">{{ h.nombrehito }} — {{ h.nombremunicipio }}, {{ h.nombreestado }}</option>
          </select>
          <select v-else v-model="servicioSel" aria-label="Servicio">
            <option v-for="s in servicios" :key="s.codigoservicio" :value="s.codigoservicio">{{ s.nombreservicio }} — {{ s.oferente }}</option>
          </select>
        </div>
      </div>
    </div>

    <div class="compra-fila">
      <div>
        <p class="etq">Fecha</p>
        <div class="dias">
          <button v-for="(d, i) in dias" :key="i" class="dia" :class="{ activo: diaSel === i }" :disabled="!horarioDe(d)" @click="diaSel = i">
            <small>{{ DIAS_CORTOS[d.getDay()] }}</small><strong>{{ d.getDate() }}</strong>
          </button>
        </div>
      </div>
      <div class="horas-caja">
        <p class="etq">Hora <span class="tenue mini" v-if="modo === 'hito' && hito">· horario {{ hito.horario }}</span><span class="tenue mini" v-else-if="servicio?.horaapertura">· atención {{ servicio.horaapertura }}–{{ servicio.horacierre }}</span></p>
        <div class="horas">
          <button v-for="f in franjas" :key="f.t" class="hora" :class="{ activo: horaSel === f.t }" :disabled="!f.ok" @click="horaSel = f.t">{{ f.t }}</button>
          <span v-if="!franjas.length" class="mini tenue">No abre ese día.</span>
        </div>
      </div>
      <div>
        <p class="etq">Beneficiarios</p>
        <div class="contador">
          <button class="boton secundario icono" :disabled="beneficiarios <= 1" aria-label="Menos" @click="beneficiarios--"><Icono nombre="menos" :tam="14" /></button>
          <strong>{{ beneficiarios }}</strong>
          <button class="boton secundario icono" :disabled="beneficiarios >= 10" aria-label="Más" @click="beneficiarios++"><Icono nombre="mas" :tam="14" /></button>
        </div>
        <small class="mini tenue">{{ beneficiarios }} × {{ dinero(tarifa) }}</small>
      </div>
      <div class="pagar">
        <strong class="total">{{ dinero(total) }}</strong>
        <button class="boton grande" :disabled="!puedePagar || emitiendo" @click="pagar">{{ emitiendo ? 'Emitiendo…' : 'Pagar y emitir' }} <Icono nombre="flecha-der" :tam="15" /></button>
        <small class="mini tenue">Nace «emitido» con un código único.</small>
      </div>
    </div>
  </section>

  <!-- ================= Listado y detalle ================= -->
  <div class="col-lateral">
    <section class="tarjeta">
      <div class="tarjeta-cab">
        <h2>Mis credenciales</h2>
        <div class="segmento">
          <button :class="{ activo: pestana === 'proximas' }" @click="pestana = 'proximas'">Próximas · {{ proximas.length }}</button>
          <button :class="{ activo: pestana === 'historial' }" @click="pestana = 'historial'">Historial · {{ historial.length }}</button>
        </div>
      </div>
      <p v-if="!lista.length" class="vacio">{{ pestana === 'proximas' ? 'No tienes credenciales próximas. ¡Compra una arriba!' : 'Aún no hay historial.' }}</p>
      <button v-for="c in lista" :key="c.codigocredencial" class="cred" :class="{ activo: elegida?.codigocredencial === c.codigocredencial }" @click="elegida = c">
        <MiniPaisaje class="cred-foto" :variante="String(c.objeto).length" />
        <div class="cred-txt">
          <small class="tipo">{{ c.tipoobjeto === 'hito' ? 'Hito' : 'Servicio' }}</small>
          <strong>{{ c.objeto }}</strong>
          <small>{{ diaCorto(c.fechahoraprogramada) }} {{ fechaCorta(c.fechahoraprogramada) }} · {{ hora(c.fechahoraprogramada) }} · {{ c.cantidadbeneficiarios }} beneficiario{{ c.cantidadbeneficiarios > 1 ? 's' : '' }} ·
            {{ c.estatus === 'canjeado' ? 'canjeado a las ' + hora(c.fechahoracanje) : 'valida ' + (c.tipovalidador === 'guia' ? 'guía ' : '') + c.validador }}</small>
        </div>
        <strong class="cred-monto">{{ dinero(c.montoabonado) }}</strong>
        <span class="chip punto" :class="TONO[c.estatus]">{{ ESTATUS[c.estatus] }}</span>
        <Icono nombre="chevron-der" :tam="15" class="tenue" />
      </button>
    </section>

    <section v-if="elegida" class="tarjeta detalle">
      <div class="det-banda">
        <MiniPaisaje class="det-foto" :variante="String(elegida.objeto).length" />
        <span class="chip punto det-chip" :class="TONO[elegida.estatus]">{{ ESTATUS[elegida.estatus] }}</span>
      </div>
      <h2>{{ elegida.objeto }}</h2>
      <small class="tenue">{{ ubicacion(elegida) }}</small>
      <div class="qr-caja">
        <QrCodigo :texto="elegida.codigocredencial" :tam="156" />
        <strong class="mono codigo">{{ elegida.codigocredencial }}</strong>
      </div>
      <div class="det-datos">
        <div><small>Programada</small><b>{{ fecha(elegida.fechahoraprogramada) }} · {{ hora(elegida.fechahoraprogramada) }}</b></div>
        <div><small>Beneficiarios</small><b>{{ elegida.cantidadbeneficiarios }}</b></div>
        <div><small>Monto abonado</small><b>{{ dinero(elegida.montoabonado) }}</b></div>
        <div><small>Valida</small><b>{{ elegida.tipovalidador === 'guia' ? 'Guía · ' : '' }}{{ elegida.validador }}</b></div>
      </div>
      <p class="aviso info peq"><Icono nombre="info" :tam="15" /><span><b>Canje único</b> el día programado y dentro del horario de visita (RE-19).</span></p>
      <button v-if="elegida.estatus === 'emitido'" class="boton peligro bloque" @click="cancelar(elegida)"><Icono nombre="x" :tam="14" />Cancelar credencial</button>
    </section>
  </div>
</template>

<style scoped>
.compra { margin-bottom: 16px; }
.selector-obj { display: flex; align-items: center; gap: 8px; border: 1px solid var(--borde-fuerte); border-radius: 10px; padding: 4px 8px 4px 4px; }
.obj-foto { width: 34px; height: 28px; border-radius: 6px; }
.selector-obj select { border: 0; background: transparent; font-weight: 600; font-size: 12.5px; max-width: 330px; cursor: pointer; outline: none; }
.compra-fila { display: grid; grid-template-columns: auto minmax(0, 1fr) auto auto; gap: 24px; align-items: start; }
@media (max-width: 1150px) { .compra-fila { grid-template-columns: 1fr 1fr; } }
.etq { margin-bottom: 7px; }
.dias { display: flex; gap: 6px; }
.dia { width: 46px; padding: 6px 0; border-radius: 9px; border: 1px solid var(--borde-fuerte); background: #fff; cursor: pointer; display: flex; flex-direction: column; align-items: center; }
.dia small { font-size: 10.5px; color: var(--tenue); }
.dia strong { font-size: 16px; }
.dia.activo { background: var(--primario); border-color: var(--primario); color: #fff; }
.dia.activo small { color: #cdd7f5; }
.dia:disabled { opacity: .35; cursor: not-allowed; }
.horas { display: flex; flex-wrap: wrap; gap: 6px; }
.hora { padding: 6px 10px; border-radius: 8px; border: 1px solid var(--borde-fuerte); background: #fff; font-size: 12px; cursor: pointer; font-variant-numeric: tabular-nums; }
.hora.activo { border-color: var(--primario); background: var(--primario-suave); color: var(--primario); font-weight: 700; }
.hora:disabled { color: #b8bdc9; background: #f6f7fa; cursor: not-allowed; text-decoration: line-through; }
.contador { display: flex; align-items: center; gap: 12px; margin-bottom: 4px; }
.contador strong { font-size: 18px; min-width: 18px; text-align: center; }
.pagar { display: flex; flex-direction: column; align-items: flex-end; gap: 6px; }
.total { font-size: 26px; font-weight: 800; letter-spacing: -.02em; }
.cred { width: 100%; display: flex; align-items: center; gap: 12px; padding: 10px; border: 1px solid var(--borde); border-radius: 10px; background: #fff; margin-bottom: 8px; cursor: pointer; text-align: left; font: inherit; }
.cred:hover { border-color: #c3cdea; }
.cred.activo { border-color: var(--primario); background: #f8faff; box-shadow: 0 0 0 3px rgba(30, 58, 138, .08); }
.cred-foto { width: 46px; height: 46px; border-radius: 8px; flex-shrink: 0; }
.cred-txt { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 1px; }
.cred-txt .tipo { font-size: 10px; letter-spacing: .08em; text-transform: uppercase; color: var(--tenue); font-weight: 700; }
.cred-txt small { color: var(--tenue); font-size: 11.5px; }
.cred-monto { white-space: nowrap; }
.detalle { position: sticky; top: 84px; display: flex; flex-direction: column; gap: 8px; }
.det-banda { position: relative; margin: -18px -18px 4px; height: 74px; overflow: hidden; border-radius: 12px 12px 0 0; }
.det-foto { width: 100%; height: 100%; }
.det-chip { position: absolute; top: 10px; left: 12px; background: #fff; }
.qr-caja { display: flex; flex-direction: column; align-items: center; gap: 6px; padding: 10px 0; }
.codigo { letter-spacing: .12em; font-size: 13px; }
.det-datos { display: grid; grid-template-columns: 1fr 1fr; gap: 10px; padding: 10px 0; border-top: 1px solid var(--borde); }
.det-datos small { display: block; color: var(--tenue); font-size: 11px; }
.det-datos b { font-size: 12.5px; }
</style>
