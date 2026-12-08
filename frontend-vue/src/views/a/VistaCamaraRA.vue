<script setup lang="ts">
// M-13 · Vista de cámara con recursos de realidad aumentada (en el navegador) · CON-05
// Autoría: Stephany Trias
//
// Abre la cámara del dispositivo y sobrepone, como marcadores flotantes, los recursos 3D que
// devolvió CON-05 (fn_con05_recursos_ra_cercanos). La base guarda solo la referencia al archivo
// del modelo (IdRecurso3D) y su orientación; aquí se dibuja un marcador en la dirección del
// azimut, con el cubo girado según la rotación y del tamaño de la escala, y una tarjeta con la
// distancia (Haversine), el azimut, la inclinación y si el visitante ya está en el radio de activación.
// Si no hay cámara o no se da permiso, la vista funciona igual sobre un fondo simulado.
// En el teléfono se gira con la brújula; en la computadora, arrastrando o con el control.
import { computed, nextTick, onBeforeUnmount, onMounted, ref } from 'vue'
import Icono from '@/components/Icono.vue'

type Fila = Record<string, any>
const props = defineProps<{ hito: string; ubicacion: string; recursos: Fila[]; radio: number }>()
const emit = defineEmits<{ cerrar: [] }>()

const CAMPO = 60 // campo de visión horizontal, en grados
const video = ref<HTMLVideoElement | null>(null)
const escena = ref<HTMLElement | null>(null)
const ancho = ref(1280)
const alto = ref(720)
const ANCHO_FICHA = 230
const ALTO_FILA = 182
let observador: ResizeObserver | null = null
const estado = ref<'pidiendo' | 'activa' | 'sin-camara'>('pidiendo')
const motivo = ref('')
const rumbo = ref(0) // hacia dónde mira la cámara (0 = norte)
const brujula = ref(false)
let flujo: MediaStream | null = null
let cerrado = false // si se cierra mientras se pide permiso, la cámara se apaga apenas llegue

const num = (v: unknown) => { const n = Number(v); return Number.isFinite(n) ? n : 0 }
const normal = (g: number) => ((g % 360) + 540) % 360 - 180 // a [-180, 180)
const archivo = (r: Fila) => String(r.idrecurso3d ?? '').split('/').pop() || 'recurso 3D'
const PUNTOS = ['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO']
const puntoCardinal = computed(() => PUNTOS[Math.round((((rumbo.value % 360) + 360) % 360) / 45) % 8])

const marcadores = computed(() => props.recursos.map((r, i) => {
  const dif = normal(num(r.azimut) - rumbo.value)
  return {
    r, i, dif,
    distancia: num(r.distanciahorizontalm),
    visible: Math.abs(dif) <= CAMPO / 2,
    x: 50 + (dif / (CAMPO / 2)) * 40, // posición horizontal según el azimut, en % del ancho
    cubo: Math.min(1.2, Math.max(0.6, num(r.escala) || 1)), // la escala del recurso cambia el tamaño del cubo
    activo: r.dentrodeactivacion === true || r.dentrodeactivacion === 't',
  }
}))

// Acomoda las tarjetas por filas para que nunca se tapen: cada una va en la primera fila donde
// cabe; si no cabe en ninguna, se corre a la derecha de la fila menos ocupada.
const visibles = computed(() => {
  const W = ancho.value
  const base = alto.value * 0.52
  const maxFilas = Math.max(1, Math.floor((base - 150) / ALTO_FILA) + 1)
  const finFila: number[] = []
  const limite = (v: number) => Math.min(W - ANCHO_FICHA - 10, Math.max(10, v))
  return marcadores.value.filter((m) => m.visible).sort((a, b) => a.x - b.x).map((m) => {
    let izq = limite((m.x / 100) * W - ANCHO_FICHA / 2)
    let fila = finFila.findIndex((f) => izq >= f + 12)
    if (fila === -1) {
      if (finFila.length < maxFilas) { fila = finFila.length; finFila.push(-Infinity) }
      else { fila = finFila.indexOf(Math.min(...finFila)); izq = limite(finFila[fila]! + 12) }
    }
    finFila[fila] = izq + ANCHO_FICHA
    return { ...m, px: izq + ANCHO_FICHA / 2, py: base - fila * ALTO_FILA }
  })
})
const aIzquierda = computed(() => marcadores.value.filter((m) => !m.visible && m.dif < 0).length)
const aDerecha = computed(() => marcadores.value.filter((m) => !m.visible && m.dif > 0).length)

function mirarA(m: { r: Fila }) { rumbo.value = ((num(m.r.azimut) % 360) + 360) % 360 }
function girar(g: number) { rumbo.value = (((rumbo.value + g) % 360) + 360) % 360 }

// ---------------- Cámara
async function encender() {
  if (!navigator.mediaDevices?.getUserMedia) {
    estado.value = 'sin-camara'; motivo.value = 'Este navegador no permite usar la cámara.'; return
  }
  try {
    flujo = await navigator.mediaDevices.getUserMedia({ video: { facingMode: 'environment', width: { ideal: 1280 } }, audio: false })
    if (cerrado) { apagar(); return }
    estado.value = 'activa'
    await nextTick()
    if (!video.value) return
    video.value.srcObject = flujo
    await video.value.play().catch(() => undefined)
  } catch (e) {
    const nombre = (e as { name?: string })?.name
    estado.value = 'sin-camara'
    motivo.value = nombre === 'NotAllowedError' ? 'No se dio permiso a la cámara.'
      : nombre === 'NotFoundError' ? 'Este equipo no tiene cámara.' : 'No se pudo abrir la cámara.'
  }
}
function apagar() { flujo?.getTracks().forEach((t) => t.stop()); flujo = null }

// ---------------- Orientación: brújula del teléfono, arrastre o teclado
function orientacion(e: DeviceOrientationEvent) {
  const brujulaIos = (e as DeviceOrientationEvent & { webkitCompassHeading?: number }).webkitCompassHeading
  if (typeof brujulaIos === 'number') { brujula.value = true; rumbo.value = brujulaIos; return }
  if (e.absolute && typeof e.alpha === 'number') { brujula.value = true; rumbo.value = (360 - e.alpha) % 360 }
}
let arrastre: number | null = null
function abajo(e: PointerEvent) { arrastre = e.clientX }
function mover(e: PointerEvent) {
  if (arrastre === null) return
  girar(-(e.clientX - arrastre) * 0.25)
  arrastre = e.clientX
}
function arriba() { arrastre = null }
function tecla(e: KeyboardEvent) {
  if (e.key === 'Escape') { e.stopImmediatePropagation(); emit('cerrar') }
  else if (e.key === 'ArrowLeft') girar(-10)
  else if (e.key === 'ArrowRight') girar(10)
}

onMounted(() => {
  // Arranca mirando hacia el primer recurso, para que se vea algo de inmediato.
  const primero = props.recursos[0]
  if (primero) rumbo.value = ((num(primero.azimut) % 360) + 360) % 360
  window.addEventListener('keydown', tecla, true)
  window.addEventListener('deviceorientationabsolute', orientacion as EventListener)
  window.addEventListener('deviceorientation', orientacion as EventListener)
  if (escena.value) {
    const medir = () => { ancho.value = escena.value?.clientWidth || 1280; alto.value = escena.value?.clientHeight || 720 }
    medir()
    observador = new ResizeObserver(medir)
    observador.observe(escena.value)
  }
  encender()
})
onBeforeUnmount(() => {
  cerrado = true
  apagar()
  observador?.disconnect()
  window.removeEventListener('keydown', tecla, true)
  window.removeEventListener('deviceorientationabsolute', orientacion as EventListener)
  window.removeEventListener('deviceorientation', orientacion as EventListener)
})
</script>

<template>
  <Teleport to="body">
    <div class="ra" role="dialog" aria-label="Vista de cámara con realidad aumentada">
      <div ref="escena" class="escena" @pointerdown="abajo" @pointermove="mover" @pointerup="arriba" @pointerleave="arriba">
        <video v-show="estado === 'activa'" ref="video" muted playsinline />
        <div v-if="estado !== 'activa'" class="fondo-simulado" />
        <div class="mira" />

        <!-- Marcadores de los recursos 3D dentro del campo de visión -->
        <div v-for="m in visibles" :key="m.i" class="marcador" :class="{ activo: m.activo }"
             :style="{ left: m.px + 'px', top: m.py + 'px' }">
          <div class="cubo-caja" :style="{ transform: `scale(${m.cubo})` }">
            <div class="cubo" :style="{ transform: `rotateX(-20deg) rotateY(${Number(m.r.rotacion) + 35}deg)` }">
              <i class="c1" /><i class="c2" /><i class="c3" /><i class="c4" /><i class="c5" /><i class="c6" />
            </div>
          </div>
          <div class="ficha">
            <b>{{ archivo(m.r) }}</b>
            <small>{{ m.r.nombrehito }} · anclaje {{ m.r.numeroanclaje }}</small>
            <small>{{ Math.round(m.distancia) }} m · altura {{ Number(m.r.diferenciaaltitudm).toFixed(1) }} m</small>
            <small>az. {{ Number(m.r.azimut) }}° · incl. {{ Number(m.r.inclinacion) }}° · rot. {{ Number(m.r.rotacion) }}° · esc. {{ Number(m.r.escala) }}</small>
            <span class="chip" :class="m.activo ? 'si' : 'no'">
              {{ m.activo ? 'Dentro del radio: se activa' : `Se activa a ${Math.round(Number(m.r.radioactivacionm))} m` }}
            </span>
          </div>
        </div>

        <!-- Recursos fuera del campo de visión -->
        <button v-if="aIzquierda" class="borde izq" @click.stop="girar(-30)"><Icono nombre="flecha-izq" :tam="16" />{{ aIzquierda }} más</button>
        <button v-if="aDerecha" class="borde der" @click.stop="girar(30)">{{ aDerecha }} más<Icono nombre="flecha-der" :tam="16" /></button>
      </div>

      <header class="barra arriba">
        <div>
          <b>{{ hito }}</b>
          <small>M-13 · CON-05 · {{ recursos.length }} recurso(s) 3D a menos de {{ radio }} m · {{ ubicacion }}</small>
          <small v-if="estado !== 'activa'" class="aviso-camara">
            {{ estado === 'pidiendo' ? 'Pidiendo permiso para usar la cámara…' : `${motivo} Se muestra una vista simulada.` }}
          </small>
        </div>
        <button class="cerrar" title="Cerrar (Esc)" @click="emit('cerrar')"><Icono nombre="x" :tam="20" /></button>
      </header>

      <footer class="barra abajo">
        <div class="brujula">
          <Icono nombre="ubicacion" :tam="15" />
          <b>{{ Math.round(rumbo) }}° {{ puntoCardinal }}</b>
          <small>{{ brujula ? 'brújula del teléfono' : 'arrastra la imagen o usa ← →' }}</small>
        </div>
        <input v-model.number="rumbo" class="giro" type="range" min="0" max="359" step="1" aria-label="Hacia dónde mira la cámara" />
        <div class="lista">
          <button v-for="m in marcadores" :key="m.i" :class="{ activo: m.activo, actual: m.visible }" @click="mirarA(m)">
            {{ archivo(m.r) }} · {{ Math.round(m.distancia) }} m
          </button>
        </div>
        <small class="nota">El visor carga el archivo indicado (IdRecurso3D) en la posición, azimut, inclinación, rotación y escala guardados en ANCLAJE_RA. La base guarda la referencia al modelo, no el modelo.</small>
      </footer>
    </div>
  </Teleport>
</template>

<style scoped>
.ra { position: fixed; inset: 0; z-index: 2000; background: #0b1020; color: #fff; display: flex; flex-direction: column; }
.escena { position: absolute; inset: 0; overflow: hidden; touch-action: none; cursor: grab; user-select: none; }
.escena:active { cursor: grabbing; }
video { width: 100%; height: 100%; object-fit: cover; display: block; }
.fondo-simulado { position: absolute; inset: 0;
  background: linear-gradient(180deg, #7fb6e6 0%, #b9dcf2 48%, #6f8f5a 52%, #3f5a35 100%); }
.aviso-camara { color: #fde68a; }
.mira { position: absolute; left: 50%; top: 50%; width: 26px; height: 26px; margin: -13px; border: 2px solid rgba(255,255,255,.7); border-radius: 50%; pointer-events: none; }
.marcador { position: absolute; transform: translate(-50%, -50%); width: 230px; display: flex; flex-direction: column; align-items: center; gap: 6px; pointer-events: none; transition: left .15s linear, top .15s linear; }
.cubo-caja { width: 40px; height: 40px; margin-top: 8px; transform-origin: 50% 100%; }
.ficha { background: rgba(12, 22, 48, .82); border: 1px solid rgba(255,255,255,.25); border-radius: 12px; padding: 8px 12px;
  display: flex; flex-direction: column; gap: 2px; width: 100%; box-sizing: border-box; text-align: center; backdrop-filter: blur(4px); }
.ficha b { font-size: 13px; word-break: break-all; }
.ficha small { font-size: 11px; opacity: .85; }
.chip { margin-top: 4px; font-size: 11px; border-radius: 999px; padding: 2px 8px; align-self: center; }
.chip.si { background: #16a34a; }
.chip.no { background: rgba(255,255,255,.18); }
.marcador.activo .ficha { border-color: #4ade80; box-shadow: 0 0 0 3px rgba(74, 222, 128, .35); }
.cubo { width: 40px; height: 40px; position: relative; transform-style: preserve-3d; }
.cubo i { position: absolute; inset: 0; border: 2px solid rgba(147, 197, 253, .95); background: rgba(59, 130, 246, .28); }
.marcador.activo .cubo i { border-color: rgba(134, 239, 172, .95); background: rgba(34, 197, 94, .3); }
.c1 { transform: translateZ(20px); } .c2 { transform: rotateY(180deg) translateZ(20px); }
.c3 { transform: rotateY(90deg) translateZ(20px); } .c4 { transform: rotateY(-90deg) translateZ(20px); }
.c5 { transform: rotateX(90deg) translateZ(20px); } .c6 { transform: rotateX(-90deg) translateZ(20px); }
.borde { position: absolute; top: 78px; background: rgba(12, 22, 48, .8); color: #fff; border: 1px solid rgba(255,255,255,.3);
  border-radius: 999px; padding: 8px 12px; display: flex; align-items: center; gap: 6px; font-size: 12px; cursor: pointer; }
.borde.izq { left: 14px; } .borde.der { right: 14px; }
.barra { position: relative; z-index: 2; background: linear-gradient(rgba(5, 10, 25, .85), rgba(5, 10, 25, .55)); padding: 12px 18px; }
.arriba { display: flex; justify-content: space-between; align-items: center; gap: 12px; }
.arriba div { display: flex; flex-direction: column; gap: 2px; }
.arriba small { opacity: .8; font-size: 12px; }
.cerrar { background: rgba(255,255,255,.14); border: 0; color: #fff; width: 38px; height: 38px; border-radius: 50%; display: grid; place-items: center; cursor: pointer; }
.abajo { margin-top: auto; display: flex; flex-direction: column; gap: 8px; background: linear-gradient(rgba(5, 10, 25, .55), rgba(5, 10, 25, .9)); }
.brujula { display: flex; align-items: center; gap: 8px; font-size: 13px; }
.brujula small { opacity: .75; }
.giro { width: 100%; accent-color: #60a5fa; }
.lista { display: flex; gap: 6px; flex-wrap: wrap; }
.lista button { background: rgba(255,255,255,.12); color: #fff; border: 1px solid rgba(255,255,255,.2); border-radius: 999px; padding: 4px 10px; font-size: 11.5px; cursor: pointer; }
.lista button.actual { border-color: #93c5fd; }
.lista button.activo { background: rgba(22, 163, 74, .55); }
.nota { opacity: .7; font-size: 11px; }
</style>
