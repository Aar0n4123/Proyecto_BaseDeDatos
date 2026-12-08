<script setup lang="ts">
// M-08 · Validador de credenciales (escaneo y resultado) · Autoría: Nadibeth Buiz
// CON-07: ¿es auténtica y válida hoy? (fn_con07_validar_credencial) y experiencias vigentes que aplican.
// VA-C-01: canje en un paso (fn_canjear_credencial): valida y marca «canjeado» en la misma operación.
// El horario (RR-C-09 / RR-C-10) lo revisa el trigger de la base; si lo viola, el canje no se registra.
// Rol: comercio o guía asignado como validador.
import { computed, nextTick, onBeforeUnmount, onMounted, ref } from 'vue'
import jsQR from 'jsqr'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { avisar } from '@/stores/ui'
import { fecha, fechaLarga, hora } from '@/lib/formato'
import Icono from '@/components/Icono.vue'
import Modal from '@/components/Modal.vue'
import QrCodigo from '@/components/QrCodigo.vue'

type Fila = Record<string, any>
type Estado = 'ok' | 'mal' | 'nd'
interface Intento { hora: string; codigo: string; objeto: string; titular: string; benef: number | string; exito: boolean; motivo: string }

const codigo = ref('')
const procesando = ref(false)
const resultado = ref<{ exito: boolean; titulo: string; mensaje: string; v: Fila; checks: { texto: string; estado: Estado }[]; momento: Date } | null>(null)
const experiencia = ref<Fila | null>(null)
const delDia = ref<Fila[]>([])
const verCredencial = ref(false)

const CLAVE = computed(() => `rutasvenezuela.intentos.${sesion.usuario?.idUsuario}.${new Date().toDateString()}`)
const intentos = ref<Intento[]>([])
function guardarIntentos() { try { sessionStorage.setItem(CLAVE.value, JSON.stringify(intentos.value)) } catch { /* sin almacenamiento */ } }

async function cargarDelDia() {
  try { delDia.value = (await http.get(`/c/usuarios/${sesion.usuario!.idUsuario}/credenciales-del-dia`)).data } catch { delDia.value = [] }
}
onMounted(() => {
  try { intentos.value = JSON.parse(sessionStorage.getItem(CLAVE.value) ?? '[]') } catch { intentos.value = [] }
  cargarDelDia()
})
const canjeadasHoy = computed(() => delDia.value.filter((c) => c.estatus === 'canjeado').length)

async function validar(c?: string) {
  const cod = (c ?? codigo.value).trim().toUpperCase()
  if (!cod) return
  codigo.value = cod
  procesando.value = true
  experiencia.value = null
  try {
    const v: Fila = (await http.get(`/c/credenciales/${encodeURIComponent(cod)}/validar`)).data
    const momento = new Date()
    let exito = false, mensaje = v.motivo as string
    // Por la seguridad por fila, cada validador solo ve las credenciales que le tocan.
    if (!v.autentica) mensaje = 'No existe o no te toca validarla: cada credencial la valida el comercio o guía que ofrece el servicio, o el guía de la zona si es la entrada a un hito.'
    const checks: { texto: string; estado: Estado }[] = [
      { texto: 'La credencial existe y es tuya para validar', estado: v.autentica ? 'ok' : 'mal' },
      { texto: 'Su estatus es «emitido»', estado: !v.autentica ? 'nd' : v.estatus === 'emitido' ? 'ok' : 'mal' },
      { texto: `Hoy es el día programado${v.fechahoraprogramada ? ` (${fecha(v.fechahoraprogramada).slice(0, 5)})` : ''}`,
        estado: !v.autentica ? 'nd' : String(v.fechahoraprogramada ?? '').slice(0, 10) === new Date().toLocaleDateString('sv') ? 'ok' : 'mal' },
      { texto: 'Dentro del horario de atención', estado: 'nd' },
    ]
    if (v.validahoy) {
      const r: Fila = (await http.post(`/c/credenciales/${encodeURIComponent(cod)}/canjear`, { idUsuarioValidador: sesion.usuario!.idUsuario })).data
      exito = !!r.exito
      mensaje = r.mensaje
      if (exito) checks[3]!.estado = 'ok'
      else if (/horario/i.test(mensaje)) checks[3]!.estado = 'mal'
      else if (/otro validador/i.test(mensaje)) checks.splice(1, 0, { texto: 'Está asignada a este validador', estado: 'mal' })
    }
    resultado.value = { exito, titulo: exito ? 'Canje registrado' : 'Credencial rechazada', mensaje, v, checks, momento }
    intentos.value.unshift({ hora: hora(momento.toTimeString()), codigo: cod, objeto: v.objeto ?? '—', titular: v.visitante ?? '—',
      benef: v.beneficiarios ?? '—', exito, motivo: exito ? 'Canjeado' : resumen(mensaje) })
    guardarIntentos()
    if (v.autentica) {
      try { experiencia.value = (await http.get(`/c/credenciales/${encodeURIComponent(cod)}/experiencias`)).data[0] ?? null } catch { experiencia.value = null }
    }
    if (exito) { avisar(mensaje); cargarDelDia() }
  } catch (e) {
    avisar(mensajeError(e), 'error')
  } finally {
    procesando.value = false
  }
}
function resumen(m: string) {
  if (/no existe|auténtica|no te toca/i.test(m)) return 'no existe o no es tuya'
  if (/canjead/i.test(m)) return 'ya canjeada'
  if (/cancel/i.test(m)) return 'cancelada'
  if (/venci/i.test(m)) return 'vencida'
  if (/futura|no para hoy|ya pasó/i.test(m)) return 'fuera de fecha'
  if (/horario/i.test(m)) return 'fuera de horario'
  if (/otro validador/i.test(m)) return 'otro validador'
  return m
}
function otra() { resultado.value = null; experiencia.value = null; codigo.value = '' }

// ---------------- Cámara: escaneo real del QR
// Se pide permiso a la cámara (getUserMedia; funciona en localhost o https) y se analizan unos 7
// cuadros por segundo. Si el navegador trae BarcodeDetector (Chrome en Android y Mac) se usa ese
// lector; si no (Chrome y Edge en Windows, Firefox), se usa jsQR, un lector en JavaScript puro.
// Al leer un código «CR-…» se apaga la cámara y se valida sola, igual que si se escribiera.
const video = ref<HTMLVideoElement | null>(null)
const camaraActiva = ref(false)
const estadoCamara = ref('')
const soportaCamara = typeof navigator !== 'undefined' && !!navigator.mediaDevices?.getUserMedia
let flujo: MediaStream | null = null
let cuadro = 0
let ultimo = 0
const lienzo = typeof document !== 'undefined' ? document.createElement('canvas') : null
type Detector = { detect: (v: HTMLVideoElement) => Promise<{ rawValue: string }[]> }
let detector: Detector | null = null

async function encenderCamara() {
  try {
    estadoCamara.value = 'Pidiendo permiso para usar la cámara…'
    flujo = await navigator.mediaDevices.getUserMedia({ video: { facingMode: 'environment', width: { ideal: 1280 } }, audio: false })
    camaraActiva.value = true
    await nextTick()
    if (!video.value) return apagarCamara()
    video.value.srcObject = flujo
    await video.value.play()
    const BD = (window as unknown as { BarcodeDetector?: new (o: { formats: string[] }) => Detector }).BarcodeDetector
    detector = BD ? new BD({ formats: ['qr_code'] }) : null
    estadoCamara.value = 'Apunta al código QR de la credencial'
    cuadro = requestAnimationFrame(analizar)
  } catch (e) {
    const nombre = (e as { name?: string })?.name
    avisar(nombre === 'NotAllowedError' ? 'No diste permiso para usar la cámara. Puedes escribir el código.'
      : nombre === 'NotFoundError' ? 'Este equipo no tiene cámara. Escribe el código de la credencial.'
      : 'No se pudo abrir la cámara. Escribe el código de la credencial.', 'info', 6000)
    apagarCamara()
  }
}

async function analizar(t: number) {
  if (!camaraActiva.value || !video.value) return
  if (t - ultimo > 140 && video.value.readyState >= 2 && !procesando.value) {
    ultimo = t
    const texto = await leerCuadro(video.value)
    if (texto) {
      const cod = texto.toUpperCase().match(/CR-[A-Z0-9]{9}/)?.[0]
      if (cod) {
        navigator.vibrate?.(120)
        apagarCamara()
        validar(cod)
        return
      }
      estadoCamara.value = 'Ese QR no es de una credencial de RutasVenezuela'
    }
  }
  cuadro = requestAnimationFrame(analizar)
}

async function leerCuadro(v: HTMLVideoElement): Promise<string | null> {
  if (detector) {
    try { return (await detector.detect(v))[0]?.rawValue ?? null } catch { detector = null }
  }
  if (!lienzo) return null
  // se reduce el cuadro a 640 px de ancho: suficiente para leer el QR y mucho más rápido
  const escala = Math.min(1, 640 / v.videoWidth)
  const w = Math.round(v.videoWidth * escala), h = Math.round(v.videoHeight * escala)
  lienzo.width = w
  lienzo.height = h
  const ctx = lienzo.getContext('2d', { willReadFrequently: true })
  if (!ctx) return null
  ctx.drawImage(v, 0, 0, w, h)
  const img = ctx.getImageData(0, 0, w, h)
  return jsQR(img.data, w, h, { inversionAttempts: 'dontInvert' })?.data ?? null
}

function apagarCamara() {
  cancelAnimationFrame(cuadro)
  flujo?.getTracks().forEach((t) => t.stop())
  flujo = null
  camaraActiva.value = false
  estadoCamara.value = ''
}
onBeforeUnmount(apagarCamara)

const TONO_EST: Record<string, string> = { emitido: 'azul', canjeado: 'verde', cancelado: '', vencido: 'rojo' }
</script>

<template>
  <Teleport defer to="#acciones-barra">
    <span class="chip-dia"><Icono nombre="calendario" :tam="14" />{{ fechaLarga() }} · {{ delDia.length }} asignadas · {{ canjeadasHoy }} canjeadas</span>
  </Teleport>

  <div class="superior">
    <section class="tarjeta">
      <h2>Escanear</h2>
      <small class="sub">Con la cámara del equipo o un lector de códigos.</small>
      <div class="visor" :class="{ viva: camaraActiva }">
        <span class="chip-cam"><span class="punto-verde" :class="{ apagado: !camaraActiva }" />{{ camaraActiva ? 'Cámara encendida' : 'Cámara del equipo' }}</span>
        <video v-show="camaraActiva" ref="video" muted playsinline />
        <svg v-if="!camaraActiva" class="qr-fantasma" viewBox="0 0 21 21" aria-hidden="true">
          <path d="M0 0h7v7H0zM1 1v5h5V1zM2 2h3v3H2zM14 0h7v7h-7zM15 1v5h5V1zM16 2h3v3h-3zM0 14h7v7H0zM1 15v5h5v-5zM2 16h3v3H2zM9 1h1v2H9zM11 0h2v1h-2zM8 4h2v2H8zM11 3h1v3h-1zM9 8h3v1H9zM13 9h2v2h-2zM8 10h2v3H8zM16 9h1v3h-1zM18 8h3v1h-3zM10 14h3v1h-3zM14 13h1v4h-1zM9 16h2v2H9zM12 17h2v3h-2zM16 15h3v1h-3zM17 17h2v2h-2zM19 19h2v2h-2zM15 19h1v2h-1z" fill="#cfd7f5" />
        </svg>
        <span class="esquinas" aria-hidden="true"><i /><i /><i /><i /></span>
        <span class="linea" aria-hidden="true" />
        <span v-if="estadoCamara" class="estado-cam">{{ estadoCamara }}</span>
        <button v-if="soportaCamara" class="boton btn-cam" :class="camaraActiva ? 'secundario' : 'oro'" @click="camaraActiva ? apagarCamara() : encenderCamara()">
          <Icono nombre="camara" :tam="14" />{{ camaraActiva ? 'Apagar cámara' : 'Escanear con la cámara' }}
        </button>
      </div>
      <form class="pila" @submit.prevent="validar()">
        <label class="etq" for="cod">o escribe el código</label>
        <div class="fila">
          <div class="con-icono flex1">
            <Icono nombre="ticket" :tam="15" class="ico-izq" />
            <input id="cod" v-model="codigo" class="entrada mono" placeholder="CR-RV0000050" autocomplete="off" />
          </div>
          <button class="boton" :disabled="procesando || !codigo.trim()">{{ procesando ? 'Validando…' : 'Validar' }}</button>
        </div>
      </form>
    </section>

    <section class="tarjeta resultado" :class="resultado ? (resultado.exito ? 'bien' : 'malo') : ''">
      <template v-if="resultado">
        <div class="res-cab">
          <span class="sello" :class="resultado.exito ? 'ok' : 'mal'"><Icono :nombre="resultado.exito ? 'check' : 'x'" :tam="26" :grosor="2.6" /></span>
          <div>
            <h2>{{ resultado.titulo }}</h2>
            <div class="fila envolver">
              <strong class="mono">{{ resultado.v.codigo }}</strong>
              <template v-if="resultado.exito"><span class="chip azul punto">Emitido</span><Icono nombre="flecha-der" :tam="13" /><span class="chip verde punto">Canjeado</span></template>
              <span v-else-if="resultado.v.estatus" class="chip punto" :class="TONO_EST[resultado.v.estatus]">{{ resultado.v.estatus }}</span>
            </div>
            <small class="tenue">{{ fecha(resultado.momento.toLocaleDateString('sv')) }} · {{ resultado.momento.toLocaleTimeString('es-VE') }} · {{ resultado.exito ? 'en punto de acceso · VA-C-01' : resultado.mensaje }}</small>
          </div>
        </div>
        <div v-if="resultado.v.autentica" class="res-datos">
          <div><small>{{ resultado.v.tipoobjeto === 'hito' ? 'Hito' : 'Servicio' }}</small><b>{{ resultado.v.objeto }}</b></div>
          <div><small>Titular</small><b>{{ resultado.v.visitante }}</b></div>
          <div><small>Beneficiarios</small><b>{{ resultado.v.beneficiarios }}</b></div>
          <div><small>Programada</small><b>{{ hora(resultado.v.fechahoraprogramada) }}</b></div>
        </div>
        <div class="res-cuerpo">
          <ul class="checks">
            <li v-for="c in resultado.checks" :key="c.texto" :class="c.estado">
              <span><Icono :nombre="c.estado === 'ok' ? 'check' : c.estado === 'mal' ? 'x' : 'menos'" :tam="12" :grosor="3" /></span>{{ c.texto }}
            </li>
          </ul>
          <div v-if="experiencia" class="exp-vigente">
            <small>Experiencia vigente (CON-07)</small>
            <strong>{{ experiencia.titulo }}</strong>
            <span class="mini">{{ experiencia.motivo }} · −{{ Number(experiencia.porcentajedescuento) }} % hasta el {{ fecha(experiencia.fechavencimiento) }}</span>
          </div>
        </div>
        <div class="fila res-pie">
          <button v-if="resultado.v.autentica" class="boton secundario" @click="verCredencial = true">Ver credencial</button>
          <button class="boton" @click="otra"><Icono nombre="validar" :tam="15" />Validar otra credencial</button>
        </div>
      </template>
      <div v-else class="espera">
        <span class="sello nd"><Icono nombre="validar" :tam="26" /></span>
        <h2>Esperando una credencial</h2>
        <p class="tenue peq">Escanea el QR o escribe el código. Se verifica que exista, que esté «emitida», que sea para hoy y que el canje caiga en el horario; si todo está bien, queda canjeada en el mismo paso.</p>
      </div>
    </section>
  </div>

  <section class="tarjeta">
    <div class="tarjeta-cab">
      <h2>Intentos de hoy</h2>
      <small>Si se rechaza, se muestra el motivo y no se registra canje.</small>
    </div>
    <div class="tabla-marco">
      <table class="tabla">
        <thead><tr><th>Hora</th><th>Código</th><th>Servicio / hito</th><th>Titular</th><th class="num">Benef.</th><th class="der">Resultado</th></tr></thead>
        <tbody>
          <tr v-for="(i, k) in intentos" :key="k">
            <td class="fuerte">{{ i.hora }}</td><td class="mono">{{ i.codigo }}</td><td>{{ i.objeto }}</td><td>{{ i.titular }}</td><td class="num">{{ i.benef }}</td>
            <td class="der"><span class="chip punto" :class="i.exito ? 'verde' : /fecha|horario/.test(i.motivo) ? 'naranja' : 'rojo'">{{ i.exito ? 'Canjeado' : 'Rechazada · ' + i.motivo }}</span></td>
          </tr>
          <tr v-if="!intentos.length"><td colspan="6" class="vacio">Todavía no has validado credenciales hoy.</td></tr>
        </tbody>
      </table>
    </div>
    <details v-if="delDia.length" class="asignadas">
      <summary>Ver las {{ delDia.length }} credenciales asignadas para hoy</summary>
      <div class="fila envolver">
        <button v-for="c in delDia" :key="c.codigocredencial" class="chip borde codigo-btn" :title="`${c.objeto} · ${c.visitante}`" @click="validar(c.codigocredencial)">
          <span class="mono">{{ c.codigocredencial }}</span> · {{ String(c.horaprogramada).slice(0, 5) }} · <span :class="c.estatus === 'canjeado' ? 'verde-t' : ''">{{ c.estatus }}</span>
        </button>
      </div>
    </details>
  </section>

  <Modal v-if="verCredencial && resultado" :titulo="String(resultado.v.objeto)" :subtitulo="`Credencial ${resultado.v.codigo}`" :ancho="420" @cerrar="verCredencial = false">
    <div class="pila centro">
      <QrCodigo :texto="String(resultado.v.codigo)" :tam="170" />
      <strong class="mono">{{ resultado.v.codigo }}</strong>
      <div class="res-datos dos">
        <div><small>Titular</small><b>{{ resultado.v.visitante }}</b></div>
        <div><small>Programada</small><b>{{ fecha(resultado.v.fechahoraprogramada) }} · {{ hora(resultado.v.fechahoraprogramada) }}</b></div>
        <div><small>Beneficiarios</small><b>{{ resultado.v.beneficiarios }}</b></div>
        <div><small>Validador</small><b>{{ resultado.v.validador }}</b></div>
      </div>
    </div>
  </Modal>
</template>

<style scoped>
.chip-dia { display: inline-flex; align-items: center; gap: 7px; padding: 7px 12px; border-radius: 9px; background: var(--primario-suave); color: var(--primario); font-weight: 600; font-size: 12px; }
.superior { display: grid; grid-template-columns: minmax(300px, .8fr) minmax(0, 1.25fr); gap: 16px; margin-bottom: 16px; }
@media (max-width: 1050px) { .superior { grid-template-columns: 1fr; } }
.visor { position: relative; height: 200px; margin: 12px 0 14px; border-radius: 12px; overflow: hidden; display: grid; place-items: center;
  background: radial-gradient(circle at 50% 45%, #1f2f6d, #0b1640 75%); }
.visor video { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; }
.qr-fantasma { width: 92px; height: 92px; opacity: .85; }
.chip-cam { position: absolute; top: 10px; left: 10px; display: inline-flex; align-items: center; gap: 6px; font-size: 11px; color: #fff; background: rgba(0,0,0,.35); padding: 3px 9px; border-radius: 999px; z-index: 1; }
.punto-verde { width: 6px; height: 6px; border-radius: 50%; background: #4ade80; }
.esquinas i { position: absolute; width: 26px; height: 26px; border: 3px solid #f2b705; }
.esquinas i:nth-child(1) { top: 34px; left: calc(50% - 70px); border-right: 0; border-bottom: 0; border-radius: 6px 0 0 0; }
.esquinas i:nth-child(2) { top: 34px; right: calc(50% - 70px); border-left: 0; border-bottom: 0; border-radius: 0 6px 0 0; }
.esquinas i:nth-child(3) { bottom: 34px; left: calc(50% - 70px); border-right: 0; border-top: 0; border-radius: 0 0 0 6px; }
.esquinas i:nth-child(4) { bottom: 34px; right: calc(50% - 70px); border-left: 0; border-top: 0; border-radius: 0 0 6px 0; }
.linea { position: absolute; left: calc(50% - 64px); width: 128px; height: 2px; background: #f2b705; box-shadow: 0 0 10px #f2b705; animation: barrido 2.4s ease-in-out infinite alternate; top: 44px; }
@keyframes barrido { to { top: 154px; } }
@media (prefers-reduced-motion: reduce) { .linea { animation: none; top: 99px; } }
.btn-cam { position: absolute; bottom: 10px; right: 10px; z-index: 2; padding: 6px 11px; font-size: 12px; }
.visor.viva { height: 260px; }
.visor.viva .linea { animation-duration: 1.6s; }
.punto-verde.apagado { background: #94a3b8; }
.estado-cam { position: absolute; left: 10px; bottom: 12px; z-index: 2; max-width: 55%; font-size: 11.5px; color: #fff; background: rgba(0,0,0,.45); padding: 4px 9px; border-radius: 8px; }
.flex1 { flex: 1; }
.resultado { display: flex; flex-direction: column; gap: 14px; }
.resultado.bien { border-color: #bfe5cc; }
.resultado.malo { border-color: #f3c9cb; }
.res-cab { display: flex; gap: 14px; align-items: flex-start; }
.res-cab h2 { font-size: 18px; margin-bottom: 4px; }
.sello { width: 50px; height: 50px; border-radius: 50%; display: grid; place-items: center; flex-shrink: 0; color: #fff; }
.sello.ok { background: #16a34a; box-shadow: 0 0 0 6px var(--verde-suave); }
.sello.mal { background: #dc2626; box-shadow: 0 0 0 6px var(--rojo-suave); }
.sello.nd { background: var(--primario-suave); color: var(--primario); }
.res-datos { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 10px; padding: 12px 0; border-top: 1px solid var(--borde); border-bottom: 1px solid var(--borde); }
.res-datos.dos { grid-template-columns: 1fr 1fr; width: 100%; }
.res-datos small { display: block; color: var(--tenue); font-size: 11px; }
.res-datos b { font-size: 12.5px; }
.res-cuerpo { display: flex; gap: 16px; align-items: flex-start; flex-wrap: wrap; }
.checks { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 8px; flex: 1; min-width: 230px; font-size: 13px; }
.checks li { display: flex; align-items: center; gap: 9px; }
.checks li > span { width: 18px; height: 18px; border-radius: 50%; display: grid; place-items: center; color: #fff; flex-shrink: 0; }
.checks li.ok > span { background: #16a34a; }
.checks li.mal > span { background: #dc2626; }
.checks li.mal { color: var(--rojo); font-weight: 600; }
.checks li.nd > span { background: #cbd2df; }
.checks li.nd { color: var(--tenue); }
.exp-vigente { width: 250px; padding: 12px; border-radius: 10px; background: var(--oro-suave); border: 1px solid #f6e2a1; display: flex; flex-direction: column; gap: 3px; }
.exp-vigente small { font-size: 10px; letter-spacing: .08em; text-transform: uppercase; font-weight: 700; color: #8a6200; }
.res-pie { justify-content: flex-end; margin-top: auto; }
.espera { display: flex; flex-direction: column; align-items: center; text-align: center; gap: 10px; padding: 30px 20px; margin: auto 0; }
.espera p { max-width: 420px; }
.der { text-align: right; }
.asignadas { margin-top: 12px; font-size: 12.5px; }
.asignadas summary { cursor: pointer; color: var(--primario); font-weight: 600; margin-bottom: 10px; }
.codigo-btn { cursor: pointer; }
.verde-t { color: var(--verde); }
.centro { align-items: center; }
</style>
