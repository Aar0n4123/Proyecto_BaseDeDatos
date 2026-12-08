<script setup lang="ts">
// M-01 · Inicio de sesión (REQ-C-01) · Autoría: Nadibeth Buiz
// Izquierda: ilustración del Salto Ángel al atardecer; una guacamaya roja llega volando y se posa
// en el borde del Auyantepui (animación solo con CSS: transform y opacity, sin librerías, y se
// desactiva si el sistema pide «reducir movimiento»). Derecha: identificador según el tipo de
// actor + contraseña. La contraseña se verifica en la base con bcrypt (fn_autenticar).
import { computed, onBeforeUnmount, onMounted, reactive, ref, watch } from 'vue'
import { RouterLink, useRoute, useRouter } from 'vue-router'
import { http, mensajeError } from '@/api/http'
import { sesion, type TipoActor } from '@/stores/sesion'
import Icono from '@/components/Icono.vue'

const router = useRouter()
const route = useRoute()
const expirada = route.query.expirada === '1'

const TIPOS: { valor: TipoActor; titulo: string; icono: string }[] = [
  { valor: 'visitante', titulo: 'Visitante', icono: 'perfil' },
  { valor: 'guia', titulo: 'Guía', icono: 'explorar' },
  { valor: 'comercio', titulo: 'Comercio', icono: 'tienda' },
  { valor: 'institucion', titulo: 'Institución', icono: 'institucion' },
  { valor: 'funcionario', titulo: 'Funcionario', icono: 'documento' },
]

const TIPOS_INTERNOS: { valor: TipoActor; titulo: string; icono: string }[] = [
  { valor: 'admin', titulo: 'Administrador', icono: 'escudo' },
  { valor: 'auditor', titulo: 'Auditor', icono: 'vista' },
]

const RECORDADO = 'rutasvenezuela.recordado'
const form = reactive({ tipo: 'visitante' as TipoActor, tipoDocumento: 'cédula', id1: '', id2: '', clave: '', recordar: false })
const verClave = ref(false)
const enviando = ref(false)
const error = ref('')
const olvido = ref(false)
const cifras = ref<{ hitos: number; rutas: number; estados: number } | null>(null)

onMounted(async () => {
  try {
    const r = JSON.parse(localStorage.getItem(RECORDADO) ?? 'null')
    if (r) { restaurando = r.tipo !== form.tipo; Object.assign(form, r, { recordar: true }) }
  } catch { /* sin datos recordados */ }
  try { cifras.value = (await http.get('/publico/estadisticas')).data } catch { cifras.value = null }
})
let restaurando = false // al restaurar «Recordarme» no se borran los datos recién puestos
watch(() => form.tipo, () => {
  error.value = ''
  if (restaurando) { restaurando = false; return }
  form.id1 = ''; form.id2 = ''
})

const etiquetas = computed(() => ({
  visitante: { id1: 'Número de documento', ph1: form.tipoDocumento === 'cédula' ? '27845613' : 'Número de pasaporte' },
  guia: { id1: 'Número RTN', ph1: 'RTN-0100231', id2: 'Código de licencia', ph2: 'LIC-DC-0451' },
  comercio: { id1: 'RIF del comercio', ph1: 'J-40123456-7' },
  institucion: { id1: 'RIF de la institución', ph1: 'G-20003456-1' },
  funcionario: { id1: 'Cédula', ph1: 'V-19456321' },
  admin: { id1: 'Usuario administrador', ph1: 'admin' },
  auditor: { id1: 'Usuario auditor', ph1: 'auditor' },
}[form.tipo] as { id1: string; ph1: string; id2?: string; ph2?: string }))

/** Acepta la cédula con o sin «V-», como la escribe la gente. */
function normalizarCedula(v: string) {
  const s = v.trim().toUpperCase().replace(/\./g, '')
  return /^\d{6,9}$/.test(s) ? 'V-' + s : s.replace(/^([VE])(\d)/, '$1-$2')
}

async function entrar() {
  error.value = ''
  enviando.value = true
  let id1 = form.id1.trim(), id2: string | null = form.id2.trim() || null
  if (form.tipo === 'visitante') {
    id2 = form.tipoDocumento === 'cédula' ? normalizarCedula(form.id1) : form.id1.trim()
    id1 = form.tipoDocumento
  } else if (form.tipo === 'funcionario') {
    id1 = normalizarCedula(form.id1)
  } else if (form.tipo === 'admin' || form.tipo === 'auditor') {
    id1 = id1.toLowerCase()
    id2 = null
  } else {
    id1 = id1.toUpperCase()
    id2 = id2 ? id2.toUpperCase() : null
  }
  try {
    const { data } = await http.post('/auth/login', { tipoActor: form.tipo, id1, id2, clave: form.clave })
    sesion.iniciar(data, form.recordar)
    try {
      if (form.recordar) localStorage.setItem(RECORDADO, JSON.stringify({ tipo: form.tipo, tipoDocumento: form.tipoDocumento, id1: form.id1, id2: form.id2 }))
      else localStorage.removeItem(RECORDADO)
    } catch { /* sin almacenamiento */ }
    router.push('/')
  } catch (e) {
    error.value = mensajeError(e)
  } finally {
    enviando.value = false
  }
}

// ---------------------------------------------------------------------------------------------
// La guacamaya mira el puntero · Autoría: Nadibeth Buiz
// Cuando ya se posó, gira la cabeza (±28°) y mueve la pupila hacia el puntero; si el puntero pasa
// a su espalda (el formulario está a la derecha), se voltea. Mientras escribes mira el campo, y
// asiente con cada tecla. Con la contraseña oculta mira para otro lado (no espía); si la muestras
// con el ojo, se asoma. Todo se calcula con requestAnimationFrame y se escribe directo en los
// atributos transform del SVG (sin volver a dibujar el formulario). Se apaga con «reducir
// movimiento» y en pantallas táctiles.
const lienzo = ref<SVGSVGElement | null>(null)
const giroEl = ref<SVGGElement | null>(null)
const cabezaEl = ref<SVGGElement | null>(null)
const pupilaEl = ref<SVGCircleElement | null>(null)
const siguiendo = ref(false)
const PATAS = { x: 522, y: 431 } // dónde se posa, en coordenadas del dibujo
const actual = { giro: 1, angulo: 0, px: 0, py: 0 }
let objetivo = { giro: 1, angulo: 0, px: 0, py: 0 }
let asentir = 0
let cuadro = 0
let temporizadorLlegada = 0
const puedeMoverse = typeof window !== 'undefined'
  && !window.matchMedia('(prefers-reduced-motion: reduce)').matches && window.matchMedia('(hover: hover)').matches

function apuntarA(x: number, y: number) {
  const svg = lienzo.value
  const ctm = svg?.getScreenCTM()
  if (!svg || !ctm || !siguiendo.value) return
  const p = new DOMPoint(x, y).matrixTransform(ctm.inverse())
  const dxPatas = p.x - PATAS.x
  // se voltea solo si el puntero queda claramente a un lado (evita que tiemble en el medio)
  const giro = dxPatas > 26 ? -1 : dxPatas < -26 ? 1 : objetivo.giro
  const dx = (p.x - (PATAS.x - 5 * giro)) * giro // en el dibujo, «al frente» es hacia la izquierda
  const dy = p.y - (PATAS.y - 49)
  const angulo = Math.max(-28, Math.min(28, (Math.atan2(-dy, -dx) * 180) / Math.PI))
  const d = Math.hypot(dx, dy) || 1
  objetivo = { giro, angulo, px: (dx / d) * 0.6, py: (dy / d) * 0.6 }
  animar()
}
function mirarParaOtroLado() {
  objetivo = { giro: 1, angulo: -22, px: -0.5, py: 0.55 }
  animar()
}
function animar() {
  if (!cuadro) cuadro = requestAnimationFrame(paso)
}
function paso() {
  actual.giro += (objetivo.giro - actual.giro) * 0.2
  actual.angulo += (objetivo.angulo + asentir - actual.angulo) * 0.18
  actual.px += (objetivo.px - actual.px) * 0.25
  actual.py += (objetivo.py - actual.py) * 0.25
  asentir *= 0.82
  giroEl.value?.setAttribute('transform', `scale(${actual.giro.toFixed(3)} 1)`)
  cabezaEl.value?.setAttribute('transform', `rotate(${actual.angulo.toFixed(2)} -3 -42)`)
  pupilaEl.value?.setAttribute('transform', `translate(${actual.px.toFixed(2)} ${actual.py.toFixed(2)})`)
  const quieta = Math.abs(objetivo.giro - actual.giro) < 0.005 && Math.abs(objetivo.angulo - actual.angulo) < 0.05 && Math.abs(asentir) < 0.05
  cuadro = quieta ? 0 : requestAnimationFrame(paso)
}

function alMoverPuntero(e: PointerEvent) {
  if (e.pointerType === 'mouse') apuntarA(e.clientX, e.clientY)
}
/** Punto aproximado del cursor de texto dentro del campo (para que la mirada avance al escribir). */
function mirarCampo(el: HTMLInputElement | HTMLSelectElement) {
  const r = el.getBoundingClientRect()
  const largo = el instanceof HTMLInputElement ? el.value.length : 0
  apuntarA(r.left + 12 + Math.min(r.width - 24, largo * 7.4), r.top + r.height / 2)
}
function alEnfocar(e: FocusEvent) {
  const el = e.target
  if (!(el instanceof HTMLInputElement || el instanceof HTMLSelectElement) || el.type === 'checkbox') return
  if (el.id === 'clave' && !verClave.value) mirarParaOtroLado()
  else mirarCampo(el)
}
function alEscribir(e: Event) {
  const el = e.target
  if (!(el instanceof HTMLInputElement) || !siguiendo.value) return
  asentir = el.id === 'clave' && !verClave.value ? 4 : -7 // asiente con cada tecla
  if (el.id === 'clave' && !verClave.value) mirarParaOtroLado()
  else mirarCampo(el)
}
function alSalir() {
  objetivo = { ...objetivo, angulo: 0, px: 0, py: 0 }
  animar()
}
// al mostrar la contraseña, la guacamaya se asoma; al ocultarla, vuelve a mirar para otro lado
watch(verClave, (ver) => {
  const el = document.activeElement
  if (!(el instanceof HTMLInputElement) || el.id !== 'clave') return
  if (ver) mirarCampo(el)
  else mirarParaOtroLado()
})

onMounted(() => {
  if (!puedeMoverse) return
  // empieza cuando termina de posarse (la llegada dura 0,5 s de espera + 3,6 s de vuelo)
  temporizadorLlegada = window.setTimeout(() => { siguiendo.value = true }, 4300)
  window.addEventListener('pointermove', alMoverPuntero, { passive: true })
})
onBeforeUnmount(() => {
  clearTimeout(temporizadorLlegada)
  cancelAnimationFrame(cuadro)
  window.removeEventListener('pointermove', alMoverPuntero)
})

// Solo en desarrollo: rellena una cuenta de prueba (05b / 07_seguridad) para la demostración.
const desarrollo = import.meta.env.DEV
const PRUEBA: Record<TipoActor, [string, string, string]> = {
  visitante: ['18765432', '', 'Rutas2026'],
  guia: ['RTN-0100231', 'LIC-DC-0451', 'Rutas2026'],
  comercio: ['J-40123456-7', '', 'Rutas2026'],
  institucion: ['G-20003456-1', '', 'Rutas2026'],
  funcionario: ['V-19456321', '', 'Rutas2026'],
  admin: ['admin', '', 'AdminRutas2026'],
  auditor: ['auditor', '', 'AuditorRutas2026'],
}
function usarPrueba() {
  const [a, b, c] = PRUEBA[form.tipo]
  form.tipoDocumento = 'cédula'
  form.id1 = a; form.id2 = b; form.clave = c
}
const tituloTipoActual = computed(() => [...TIPOS, ...TIPOS_INTERNOS].find((t) => t.valor === form.tipo)?.titulo ?? '')
const fmt = (n?: number) => (n ?? 0).toLocaleString('es-VE')
</script>

<template>
  <div class="login">
    <!-- ================= Ilustración ================= -->
    <section class="escena" aria-label="Salto Ángel, Parque Nacional Canaima">
      <svg ref="lienzo" class="paisaje" viewBox="0 0 640 820" preserveAspectRatio="xMaxYMax slice" aria-hidden="true">
        <defs>
          <linearGradient id="cielo" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0" stop-color="#121a54" />
            <stop offset=".42" stop-color="#2a2468" />
            <stop offset=".62" stop-color="#5d3478" />
            <stop offset=".76" stop-color="#b24f6c" />
            <stop offset=".88" stop-color="#ee8a4f" />
          </linearGradient>
          <radialGradient id="resplandor" cx=".62" cy=".64" r=".5">
            <stop offset="0" stop-color="#ffb46b" stop-opacity=".55" />
            <stop offset="1" stop-color="#ffb46b" stop-opacity="0" />
          </radialGradient>
          <linearGradient id="tepui" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0" stop-color="#3a2a55" />
            <stop offset=".5" stop-color="#261c3e" />
            <stop offset="1" stop-color="#140f24" />
          </linearGradient>
          <linearGradient id="tepuiLejos" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0" stop-color="#5b3f78" />
            <stop offset="1" stop-color="#2d2149" />
          </linearGradient>
          <linearGradient id="agua" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0" stop-color="#ffffff" stop-opacity=".95" />
            <stop offset=".7" stop-color="#e9efff" stop-opacity=".85" />
            <stop offset="1" stop-color="#ffffff" stop-opacity=".2" />
          </linearGradient>
          <linearGradient id="rio" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0" stop-color="#f6b98e" stop-opacity=".9" />
            <stop offset="1" stop-color="#e6905f" stop-opacity=".55" />
          </linearGradient>
          <linearGradient id="sombra" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0" stop-color="#07120f" stop-opacity="0" />
            <stop offset="1" stop-color="#07120f" stop-opacity=".85" />
          </linearGradient>
          <filter id="difuso" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="6" /></filter>
          <g id="estrella"><path d="M0-5 1.2-1.6 5-1.5 2-.7 3 3 0 1 -3 3 -2-.7 -5-1.5 -1.2-1.6Z" /></g>
        </defs>

        <rect width="640" height="820" fill="url(#cielo)" />
        <rect width="640" height="820" fill="url(#resplandor)" />

        <!-- estrellas tenues y el arco de ocho estrellas -->
        <g fill="#fff" opacity=".55">
          <circle cx="60" cy="70" r="1" /><circle cx="140" cy="40" r=".8" /><circle cx="230" cy="96" r="1.1" /><circle cx="300" cy="30" r=".7" />
          <circle cx="600" cy="60" r="1" /><circle cx="560" cy="250" r=".8" /><circle cx="90" cy="200" r=".7" /><circle cx="250" cy="250" r=".6" />
          <circle cx="620" cy="300" r=".7" /><circle cx="180" cy="150" r=".6" />
        </g>
        <g class="arco" fill="#fff">
          <use v-for="(p, i) in [[392,168],[410,140],[436,118],[466,106],[498,106],[528,118],[554,140],[572,168]]" :key="i"
               href="#estrella" :transform="`translate(${p[0]} ${p[1]}) scale(.95)`" :style="{ animationDelay: i * 0.35 + 's' }" />
        </g>

        <!-- tepuyes lejanos -->
        <path d="M-10 560 L-10 470 Q20 452 70 450 L190 446 Q214 448 226 470 L248 560 Z" fill="url(#tepuiLejos)" opacity=".9" />
        <path d="M150 580 L170 505 Q180 492 205 492 L290 492 Q304 494 310 510 L330 580 Z" fill="url(#tepuiLejos)" opacity=".7" />

        <!-- Auyantepui con su borde iluminado por el atardecer -->
        <path d="M300 760 L318 600 L326 520 Q330 470 340 452 Q350 436 380 434 L470 430 Q520 428 560 431 L660 436 L660 760 Z" fill="url(#tepui)" />
        <path d="M340 452 Q350 436 380 434 L470 430 Q520 428 560 431 L660 436" fill="none" stroke="#f19a5e" stroke-width="2.4" stroke-linecap="round" opacity=".85" />
        <path d="M352 440 q6-7 12-2 q5-6 11-1 q6-5 12 0 M430 432 q6-6 12-1 q6-6 12 0 q6-5 12 1 M560 433 q6-6 12-1 q6-6 13 0 q6-5 12 1 q7-5 13 1" fill="none" stroke="#1d3a2c" stroke-width="5" stroke-linecap="round" opacity=".9" />
        <g stroke="#ffffff" stroke-opacity=".05" stroke-width="2">
          <path d="M350 470v240M372 450v270M452 445v250M480 444v280M512 444v260M548 446v290M590 450v300M624 452v260" />
        </g>

        <!-- Salto Ángel: el agua baja con un brillo suave -->
        <path d="M402 434 C404 500 400 560 396 640 L414 640 C416 560 418 500 416 434 Z" fill="url(#agua)" />
        <path class="caida" d="M406 438 C407 500 405 560 403 636 M411 438 C412 500 411 560 409 636" stroke="#fff" stroke-width="1.6" stroke-dasharray="10 16" fill="none" opacity=".75" />
        <g filter="url(#difuso)" fill="#fff" opacity=".55">
          <ellipse cx="405" cy="648" rx="46" ry="16" /><ellipse cx="380" cy="660" rx="30" ry="10" /><ellipse cx="434" cy="662" rx="26" ry="9" />
        </g>

        <!-- río serpenteante hacia el frente -->
        <path d="M398 664 C380 690 420 706 392 730 C360 758 410 780 380 820 L430 820 C452 784 410 760 434 734 C460 708 420 690 418 664 Z" fill="url(#rio)" />

        <!-- selva en capas -->
        <path d="M-10 820 V650 q22-18 44-6 q18-22 44-10 q20-16 40 0 q22-20 48-4 q16-14 36 2 q14-10 30 4 L270 820Z" fill="#183b2c" />
        <path d="M-10 820 V700 q30-20 58-4 q24-24 54-6 q28-18 52 4 q26-16 50 6 q20-12 40 8 L300 820Z" fill="#11301f" />
        <path d="M440 820 V690 q20-16 40-4 q22-18 46-4 q24-16 48 0 q22-12 44 4 q18-10 34 2 V820Z" fill="#153827" />
        <path d="M470 820 V730 q26-18 52-2 q22-16 46 0 q24-14 48 4 q16-8 34 2 V820Z" fill="#0e2a1b" />
        <rect y="560" width="640" height="260" fill="url(#sombra)" />

        <!-- ============ Guacamaya roja (Ara macao) ============ -->
        <g transform="translate(522 431)">
          <g class="guacamaya">
            <!-- En vuelo -->
            <g class="vuelo">
              <path d="M10 -20 C38 -14 62 0 88 18 C80 18 74 16 70 14 C52 2 34 -6 8 -10 Z" fill="#c81e2a" />
              <path d="M70 14 C76 16 82 17 88 18 C84 20 78 22 72 20 Z" fill="#2563c9" />
              <path d="M12 -16 C36 -6 54 10 72 30 C60 24 44 12 10 -8 Z" fill="#b5172a" />
              <g class="ala-tras">
                <path d="M-2 -30 C10 -60 34 -84 66 -96 C58 -78 44 -58 18 -30 Z" fill="#1f4fb5" />
                <path d="M-2 -30 C8 -52 24 -68 46 -78 C40 -62 30 -46 12 -30 Z" fill="#f2c230" />
                <path d="M-2 -30 C4 -42 12 -50 24 -56 C20 -44 14 -36 6 -28 Z" fill="#d42430" />
              </g>
              <ellipse cx="0" cy="-24" rx="24" ry="11" transform="rotate(-14 0 -24)" fill="#d7262e" />
              <circle cx="-23" cy="-33" r="10.5" fill="#d7262e" />
              <ellipse cx="-26" cy="-33" rx="5.5" ry="6.5" fill="#f6eee4" />
              <circle cx="-26.5" cy="-34.5" r="2.2" fill="#f2c230" /><circle cx="-26.5" cy="-34.5" r="1.3" fill="#151515" />
              <path d="M-31 -38 C-41 -38 -43 -29 -38 -25 C-37 -30 -35 -32 -30 -32 Z" fill="#efe6d2" />
              <path d="M-31 -31 C-35 -30 -36 -27 -34 -24.5 C-32 -27 -30 -28 -29 -29 Z" fill="#2a2a2a" />
              <g class="ala-frente">
                <path d="M2 -28 C18 -58 44 -78 80 -86 C70 -68 52 -46 22 -24 Z" fill="#2563c9" />
                <path d="M2 -28 C14 -50 32 -64 56 -70 C48 -54 36 -40 16 -24 Z" fill="#f6cb3a" />
                <path d="M2 -28 C8 -40 18 -48 32 -52 C26 -40 18 -32 8 -24 Z" fill="#e02c36" />
              </g>
            </g>
            <!-- Posada sobre el borde del tepuy -->
            <g class="posada">
              <g ref="giroEl" class="giro">
              <path class="cola" d="M6 -14 C12 10 18 36 26 66 L20 68 C12 40 6 14 0 -10 Z" fill="#c81e2a" />
              <path d="M20 46 L26 66 L20 68 L16 50 Z" fill="#2563c9" />
              <ellipse cx="0" cy="-26" rx="11.5" ry="20" transform="rotate(14 0 -26)" fill="#d7262e" />
              <path d="M-2 -40 C10 -40 16 -28 14 -10 C14 4 16 16 20 30 C10 20 4 6 0 -8 Z" fill="#f2c230" />
              <path d="M2 -26 C12 -22 16 -8 14 6 C16 16 18 24 22 34 C12 26 6 12 4 0 Z" fill="#2563c9" />
              <path d="M-2 -40 C6 -40 10 -36 10 -30 C6 -32 2 -32 -2 -30 Z" fill="#e02c36" />
              <g ref="cabezaEl" class="cabeza" :class="{ siguiendo }">
                <circle cx="-5" cy="-49" r="9.5" fill="#d7262e" />
                <ellipse cx="-8.5" cy="-49" rx="5" ry="6" fill="#f6eee4" />
                <circle cx="-9" cy="-50.5" r="2" fill="#f2c230" /><circle ref="pupilaEl" cx="-9" cy="-50.5" r="1.2" fill="#151515" />
                <path d="M-13 -53 C-22 -53 -24 -45 -19.5 -41 C-19 -45 -17 -47 -12.5 -47.5 Z" fill="#efe6d2" />
                <path d="M-13 -46.5 C-16.5 -45.5 -17.5 -43 -16 -40.5 C-14 -43 -12.5 -44 -11.5 -45 Z" fill="#2a2a2a" />
              </g>
              <path d="M-6 -2 l-3 3 M-2 -1 l-1 3 M4 -2 l1 3 M8 -2 l3 3" stroke="#3b3b44" stroke-width="2" stroke-linecap="round" />
              </g>
            </g>
          </g>
        </g>
      </svg>

      <div class="escena-contenido">
        <div class="logo"><span class="logo-ico"><Icono nombre="ubicacion" :tam="17" :grosor="2.2" /></span>Rutas<b>Venezuela</b></div>
        <div class="lema">
          <p class="antetitulo">Del Ávila a Canaima</p>
          <h1>Descubre Venezuela,<br />una ruta a la vez.</h1>
          <p class="bajada">Hitos, rutas, guías locales y experiencias en un solo lugar, validados por las instituciones del país.</p>
        </div>
        <div class="pie-escena">
          <span class="lugar"><Icono nombre="ubicacion" :tam="13" />Salto Ángel · Parque Nacional Canaima, Bolívar</span>
          <div class="cifras">
            <div><strong>{{ cifras ? fmt(cifras.hitos) : '—' }}</strong><small>hitos registrados</small></div>
            <div><strong>{{ cifras ? fmt(cifras.rutas) : '—' }}</strong><small>rutas fijas y dinámicas</small></div>
            <div><strong>{{ cifras ? fmt(cifras.estados) : '—' }}</strong><small>entidades federales</small></div>
          </div>
        </div>
      </div>
    </section>

    <!-- ================= Formulario ================= -->
    <section class="panel">
      <div class="tricolor" aria-hidden="true"><i /><i /><i /></div>
      <form class="caja" @submit.prevent="entrar" @focusin="alEnfocar" @input="alEscribir" @focusout="alSalir">
        <h2>Bienvenido de vuelta</h2>
        <p class="sub-login">Inicia sesión con el identificador de tu cuenta.</p>

        <p class="etq">¿Cómo ingresas?</p>
        <div class="tipos" role="radiogroup" aria-label="Tipo de actor">
          <button v-for="t in TIPOS" :key="t.valor" type="button" role="radio" :aria-checked="form.tipo === t.valor"
                  class="tipo" :class="{ activo: form.tipo === t.valor }" @click="form.tipo = t.valor">
            <Icono :nombre="t.icono" :tam="18" />
            <span>{{ t.titulo }}</span>
          </button>
        </div>

        <div class="internos" role="radiogroup" aria-label="Acceso administrativo y auditoría">
          <span class="internos-etq"><Icono nombre="candado" :tam="13" />Acceso interno:</span>
          <button v-for="t in TIPOS_INTERNOS" :key="t.valor" type="button" role="radio" :aria-checked="form.tipo === t.valor"
                  class="interno-btn" :class="{ activo: form.tipo === t.valor }" @click="form.tipo = t.valor">
            <Icono :nombre="t.icono" :tam="14" />
            <span>{{ t.titulo }}</span>
          </button>
        </div>

        <div class="fila-login" :class="{ doble: form.tipo === 'visitante' || form.tipo === 'guia' }">
          <div v-if="form.tipo === 'visitante'" class="campo">
            <label for="tdoc">Tipo de documento</label>
            <select id="tdoc" v-model="form.tipoDocumento">
              <option value="cédula">Cédula</option>
              <option value="pasaporte">Pasaporte</option>
            </select>
          </div>
          <div class="campo">
            <label for="id1">{{ etiquetas.id1 }}</label>
            <input id="id1" v-model="form.id1" :placeholder="etiquetas.ph1" autocomplete="username" required />
          </div>
          <div v-if="form.tipo === 'guia'" class="campo">
            <label for="id2">{{ etiquetas.id2 }}</label>
            <input id="id2" v-model="form.id2" :placeholder="etiquetas.ph2" required />
          </div>
        </div>

        <div class="campo">
          <label for="clave">Contraseña</label>
          <div class="con-icono">
            <input id="clave" v-model="form.clave" :type="verClave ? 'text' : 'password'" autocomplete="current-password" required placeholder="••••••••" />
            <button type="button" class="ico-der ojo" :aria-label="verClave ? 'Ocultar contraseña' : 'Mostrar contraseña'" @click="verClave = !verClave">
              <Icono :nombre="verClave ? 'ojo-no' : 'ojo'" :tam="17" />
            </button>
          </div>
        </div>

        <div class="fila entre opciones">
          <label class="casilla"><input v-model="form.recordar" type="checkbox" /> Recordarme</label>
          <button type="button" class="enlace" @click="olvido = !olvido">¿Olvidaste tu contraseña?</button>
        </div>
        <p v-if="olvido" class="aviso info peq">
          <Icono nombre="candado" :tam="15" />
          <span>Tu contraseña se guarda cifrada (bcrypt) y nadie puede leerla. Pide a soporte un restablecimiento: se te asignará una temporal que cambiarás al entrar.</span>
        </p>

        <p v-if="expirada && !error" class="aviso alerta peq"><Icono nombre="reloj" :tam="15" /><span>Tu sesión venció (dura 8 horas). Inicia sesión de nuevo.</span></p>
        <p v-if="error" class="aviso error" role="alert"><Icono nombre="incidencia" :tam="15" /><span>{{ error }}</span></p>

        <button class="boton grande bloque" :disabled="enviando">
          {{ enviando ? 'Verificando…' : 'Iniciar sesión' }} <Icono v-if="!enviando" nombre="flecha-der" :tam="16" />
        </button>

        <div class="aviso info peq ayuda-id">
          <Icono nombre="info" :tam="15" />
          <span><b>Guías:</b> RTN + código de licencia · <b>Funcionarios:</b> cédula.<br /><b>Comercios e instituciones:</b> RIF.</span>
        </div>

        <p class="crear">¿Primera vez en RutasVenezuela? <RouterLink to="/registro">Crea tu cuenta</RouterLink></p>
        <button v-if="desarrollo" type="button" class="enlace prueba" @click="usarPrueba">Usar cuenta de prueba ({{ tituloTipoActual }})</button>
      </form>
      <p class="hecho">Hecho en Venezuela · 2026</p>
    </section>
  </div>
</template>

<style scoped>
.login { display: grid; grid-template-columns: 1.08fr 1fr; min-height: 100vh; background: #fff; }

/* ---------------- Escena ---------------- */
.escena { position: relative; overflow: hidden; background: #121a54; color: #fff; min-height: 100vh; }
.paisaje { position: absolute; inset: 0; width: 100%; height: 100%; }
.escena-contenido { position: relative; z-index: 1; min-height: 100vh; display: flex; flex-direction: column; padding: 34px 40px 30px; }
.logo { display: flex; align-items: center; gap: 9px; font-weight: 700; font-size: 16px; }
.logo b { color: var(--oro); font-weight: 700; }
.logo-ico { width: 30px; height: 30px; border-radius: 8px; background: #fff; color: var(--marino-900); display: grid; place-items: center; }
.lema { margin-top: 17vh; max-width: 400px; }
.antetitulo { color: #f6a35d; font-size: 11px; font-weight: 700; letter-spacing: .14em; text-transform: uppercase; margin-bottom: 10px; }
.lema h1 { font-size: 36px; line-height: 1.12; font-weight: 800; letter-spacing: -.02em; text-shadow: 0 2px 18px rgba(10, 10, 40, .35); }
.bajada { margin-top: 14px; color: #d9dcf2; font-size: 14px; max-width: 340px; }
.pie-escena { margin-top: auto; }
.lugar { display: inline-flex; align-items: center; gap: 6px; font-size: 11.5px; padding: 6px 12px; border-radius: 999px;
  background: rgba(255,255,255,.12); border: 1px solid rgba(255,255,255,.2); backdrop-filter: blur(6px); }
.cifras { display: flex; gap: 36px; margin-top: 18px; }
.cifras strong { display: block; font-size: 24px; font-weight: 800; }
.cifras small { color: #c9cde6; font-size: 11.5px; }

/* Estrellas del arco: titilan suave */
.arco use { animation: titilar 4s ease-in-out infinite; }
@keyframes titilar { 0%, 100% { opacity: 1; } 50% { opacity: .55; } }
/* Agua del salto */
.caida { animation: caer 1.6s linear infinite; }
@keyframes caer { to { stroke-dashoffset: -26; } }

/* ---- La guacamaya: llega volando en curva y se posa en el borde del tepuy ---- */
.guacamaya { animation: llegada 3.6s cubic-bezier(.33, .1, .25, 1) .5s both; }
@keyframes llegada {
  0%   { transform: translate(250px, -420px) scale(.55) rotate(10deg); opacity: 0; }
  8%   { opacity: 1; }
  45%  { transform: translate(120px, -240px) scale(.78) rotate(6deg); }
  75%  { transform: translate(34px, -86px) scale(.94) rotate(-4deg); }
  90%  { transform: translate(-4px, -14px) scale(1) rotate(-2deg); }
  100% { transform: translate(0, 0) scale(1) rotate(0); opacity: 1; }
}
.vuelo { animation: ocultar 3.6s linear .5s both; }
.posada { animation: mostrar 3.6s linear .5s both; }
@keyframes ocultar { 0%, 86% { opacity: 1; } 92%, 100% { opacity: 0; } }
@keyframes mostrar { 0%, 86% { opacity: 0; } 92%, 100% { opacity: 1; } }
.ala-frente, .ala-tras { transform-box: fill-box; transform-origin: 0% 100%; }
.ala-frente { animation: aleteo .34s ease-in-out .5s 10 alternate; }
.ala-tras { animation: aleteo-tras .34s ease-in-out .5s 10 alternate; }
@keyframes aleteo { from { transform: rotate(-6deg); } to { transform: rotate(62deg) scaleY(.75); } }
@keyframes aleteo-tras { from { transform: rotate(-4deg); } to { transform: rotate(44deg) scaleY(.8); } }
/* Ya posada: gira la cabeza y mueve la cola de vez en cuando */
.cabeza { transform-box: fill-box; transform-origin: 60% 90%; animation: mirar 6s ease-in-out 5s infinite; }
.cabeza.siguiendo { animation: none; transform-box: view-box; transform-origin: 0 0; } /* desde aquí la mueve el puntero */
@keyframes mirar { 0%, 70%, 100% { transform: rotate(0); } 76%, 86% { transform: rotate(-14deg); } }
.cola { transform-box: fill-box; transform-origin: 10% 0%; animation: cola 7s ease-in-out 5.5s infinite; }
@keyframes cola { 0%, 80%, 100% { transform: rotate(0); } 86% { transform: rotate(4deg); } 92% { transform: rotate(-3deg); } }

@media (prefers-reduced-motion: reduce) {
  .guacamaya, .vuelo, .posada, .ala-frente, .ala-tras, .cabeza, .cola, .caida, .arco use { animation: none !important; }
  .vuelo { opacity: 0; }
  .posada { opacity: 1; }
}

/* ---------------- Formulario ---------------- */
.panel { position: relative; display: flex; flex-direction: column; align-items: center; justify-content: center; padding: 48px 32px 28px; }
.tricolor { position: absolute; top: 0; left: 0; right: 0; display: flex; height: 4px; }
.tricolor i { flex: 1; }
.tricolor i:nth-child(1) { background: #f6c400; }
.tricolor i:nth-child(2) { background: #1f3f9a; }
.tricolor i:nth-child(3) { background: #d0202c; }
.caja { width: 100%; max-width: 410px; display: flex; flex-direction: column; gap: 14px; }
.caja h2 { font-size: 26px; font-weight: 800; letter-spacing: -.02em; }
.sub-login { color: var(--tenue); margin-top: -8px; margin-bottom: 4px; }
.tipos { display: grid; grid-template-columns: repeat(5, 1fr); gap: 8px; margin-top: -6px; }
.tipo { display: flex; flex-direction: column; align-items: center; gap: 5px; padding: 11px 4px 9px; border-radius: 10px; border: 1px solid var(--borde-fuerte);
  background: #fff; cursor: pointer; font-size: 11px; font-weight: 600; color: var(--texto-2); transition: all .15s; }
.tipo:hover { border-color: #9fb0e0; background: #f7f9ff; }
.tipo.activo { background: var(--primario); border-color: var(--primario); color: #fff; box-shadow: 0 6px 16px rgba(30, 58, 138, .25); }
.internos { display: flex; align-items: center; gap: 7px; flex-wrap: wrap; margin-top: -4px; }
.internos-etq { display: inline-flex; align-items: center; gap: 5px; font-size: 11.5px; color: var(--tenue); font-weight: 600; margin-right: 2px; }
.interno-btn { display: inline-flex; align-items: center; gap: 5px; padding: 5px 10px; border-radius: 999px; border: 1px solid var(--borde-fuerte);
  background: #f8f9fc; cursor: pointer; font-size: 11.5px; font-weight: 600; color: var(--texto-2); transition: all .15s; }
.interno-btn:hover { border-color: #9fb0e0; background: #eef3ff; }
.interno-btn.activo { background: var(--marino-900); border-color: var(--marino-900); color: #fff; }
.fila-login { display: grid; gap: 12px; }
.fila-login.doble { grid-template-columns: 1fr 1.25fr; }
.ojo { background: transparent; border: 0; cursor: pointer; padding: 4px; color: var(--tenue); display: grid; }
.opciones { margin-top: -2px; }
.enlace { background: none; border: 0; padding: 0; color: var(--primario); font-weight: 600; font-size: 12.5px; cursor: pointer; }
.enlace:hover { text-decoration: underline; }
.ayuda-id { margin-top: 2px; }
.crear { text-align: center; color: var(--tenue); font-size: 13px; }
.crear a { font-weight: 700; text-decoration: none; }
.prueba { align-self: center; font-size: 11.5px; color: var(--tenue); }
.hecho { margin-top: 26px; color: #a3a9b8; font-size: 11.5px; }

@media (max-width: 920px) {
  .login { grid-template-columns: 1fr; }
  .escena { min-height: 520px; }
  .lema { margin-top: 60px; }
}
</style>
