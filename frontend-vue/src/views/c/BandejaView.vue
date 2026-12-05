<script setup lang="ts">
// M-21 · Bandeja del funcionario: reportes por confirmar, incidencias en gestión y por vencer · Autoría: Nadibeth Buiz
// Representa VA-C-05 (fn_vac05_bandeja_funcionario) y, del módulo B, REQ-B-07 (confirmar/gestionar)
// y REQ-B-08 (prórroga). Las reglas las aplican los triggers de la base: la prórroga se numera sola y
// mueve la fecha estimada; al cerrar la gestión la incidencia pasa a «resuelto».
import { computed, onMounted, reactive, ref } from 'vue'
import { useRoute } from 'vue-router'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { ui, avisar } from '@/stores/ui'
import { aFecha, fecha, fechaLarga, haceCuanto, hora, isoFecha } from '@/lib/formato'
import Icono from '@/components/Icono.vue'
import Kpi from '@/components/Kpi.vue'

type Fila = Record<string, any>
const route = useRoute()
const filas = ref<Fila[]>([])
const cargando = ref(true)
const cedula = computed(() => sesion.usuario!.identificador)

async function cargar() {
  try { filas.value = (await http.get(`/c/funcionarios/${cedula.value}/bandeja-detalle`)).data } catch (e) { avisar(mensajeError(e), 'error') } finally { cargando.value = false }
}
onMounted(async () => {
  await cargar()
  if (route.query.ver === 'historial') document.getElementById('historial')?.scrollIntoView({ behavior: 'smooth' })
})

const filtro = (f: Fila) => { const q = ui.busqueda.trim().toLowerCase(); return !q || `${f.numeroreporte} ${f.afecta} ${f.narrativa} ${f.reporta}`.toLowerCase().includes(q) }
const preliminares = computed(() => filas.value.filter((f) => f.seccion === 1 && filtro(f)))
const enGestion = computed(() => filas.value.filter((f) => f.seccion === 2 && filtro(f)))
const historial = computed(() => filas.value.filter((f) => f.seccion === 3 && filtro(f)))
const porVencer = computed(() => enGestion.value.filter((f) => f.venceentresdias).length)
const historialVisible = ref(6)

const SEV: Record<string, { t: string; tono: string }> = { crítico: { t: 'Crítica', tono: 'rojo' }, medio: { t: 'Media', tono: 'naranja' }, bajo: { t: 'Baja', tono: 'azul' } }
const EST: Record<string, { t: string; tono: string }> = { preliminar: { t: 'Preliminar', tono: 'morado' }, activo: { t: 'Activa', tono: 'naranja' }, resuelto: { t: 'Resuelta', tono: 'verde' } }
const numInc = (f: Fila) => `INC-${String(f.fechahoradeteccion ?? '').slice(0, 4)}-${String(f.numeroreporte).padStart(4, '0')}`
const nombreAfectado = (f: Fila) => f.nombrehito ?? `${f.codigovia} · tramo ${f.numerotramo}`
const tipoReporta: Record<string, string> = { visitante: 'visitante', guia: 'guía', comercio: 'comercio', institucion: 'institución', funcionario: 'funcionario' }
function venceTexto(f: Fila) {
  const v = aFecha(f.fecharesolucionvigente)
  if (!v) return ''
  const d = Math.ceil((v.getTime() - Date.now()) / 86400000)
  if (d < 0) return `Vencida hace ${-d} d`
  if (d === 0) return 'Vence hoy'
  if (d === 1) return 'Vence mañana'
  return `Vence en ${d} días`
}

const ocupado = ref<number | null>(null)
async function accion(f: Fila, tipo: 'confirmar' | 'descartar' | 'cerrar', extra: Record<string, unknown> = {}) {
  if (tipo === 'descartar' && !confirm(`¿Descartar el reporte ${numInc(f)}? Quedará cerrado sin activar la incidencia.`)) return
  if (tipo === 'cerrar' && !confirm(`¿Cerrar la incidencia ${numInc(f)}? Pasará a «resuelto».`)) return
  ocupado.value = f.numeroreporte
  try {
    const { data } = await http.post(`/c/incidencias/${f.numeroreporte}/${tipo}`, { cedula: cedula.value, ...extra })
    avisar(data.mensaje)
    prorrogando.value = null
    await cargar()
  } catch (e) { avisar(mensajeError(e), 'error', 7000) } finally { ocupado.value = null }
}

// Prórroga en línea
const prorrogando = ref<number | null>(null)
const prorroga = reactive({ fecha: '', justificacion: '' })
function abrirProrroga(f: Fila) {
  const v = aFecha(f.fecharesolucionvigente) ?? new Date()
  const n = new Date(v); n.setDate(n.getDate() + 7)
  Object.assign(prorroga, { fecha: isoFecha(n), justificacion: '' })
  prorrogando.value = f.numeroreporte
}
async function guardarProrroga(f: Fila) {
  if (!prorroga.justificacion.trim()) { avisar('Escribe la justificación de la prórroga.', 'info'); return }
  ocupado.value = f.numeroreporte
  try {
    const { data } = await http.post(`/c/incidencias/${f.numeroreporte}/prorroga`, { cedula: cedula.value, nuevaFecha: `${prorroga.fecha}T18:00:00`, justificacion: prorroga.justificacion })
    avisar(data.mensaje)
    prorrogando.value = null
    await cargar()
  } catch (e) { avisar(mensajeError(e), 'error', 7000) } finally { ocupado.value = null }
}
</script>

<template>
  <Teleport defer to="#acciones-barra">
    <span class="fecha-hoy">{{ fechaLarga() }}</span>
  </Teleport>

  <div class="kpis">
    <Kpi icono="bandeja" tono="naranja" :valor="preliminares.length" etiqueta="Reportes por confirmar" />
    <Kpi icono="incidencia" tono="naranja" :valor="enGestion.length" etiqueta="Incidencias que gestiono" />
    <Kpi icono="reloj" tono="rojo" :valor="porVencer" etiqueta="Vencen en 3 días o menos" />
    <Kpi icono="documento" tono="azul" :valor="historial.length" etiqueta="Gestionadas por la institución" />
  </div>

  <p v-if="cargando" class="cargando">Cargando bandeja…</p>
  <template v-else>
    <div class="columnas">
      <!-- 1 · Preliminares -->
      <section class="tarjeta">
        <div class="tarjeta-cab">
          <div><h2>1 · Reportes preliminares por confirmar</h2><small>Ordenados por severidad y antigüedad.</small></div>
          <span class="chip naranja">{{ preliminares.length }} pendientes</span>
        </div>
        <p v-if="!preliminares.length" class="vacio">No hay reportes por confirmar. 🎉</p>
        <article v-for="f in preliminares" :key="f.numeroreporte" class="inc">
          <div class="fila envolver inc-cab">
            <span class="chip punto" :class="SEV[f.severidad]?.tono">{{ SEV[f.severidad]?.t }}</span>
            <span class="chip borde">{{ f.tipoafectado }}</span>
            <strong>{{ nombreAfectado(f) }}</strong>
            <small class="tenue derecha">{{ haceCuanto(f.fechahoradeteccion) }}</small>
          </div>
          <div class="fila inc-cuerpo">
            <div class="inc-txt">
              <p>{{ f.narrativa }}</p>
              <small class="tenue">Reportó: {{ tipoReporta[f.tiporeporta] ?? '' }} {{ f.reporta }}</small>
            </div>
            <button class="boton texto" :disabled="ocupado === f.numeroreporte" @click="accion(f, 'descartar')">Descartar</button>
            <button class="boton verde" :disabled="ocupado === f.numeroreporte" @click="accion(f, 'confirmar')"><Icono nombre="check" :tam="14" />Confirmar</button>
          </div>
        </article>
      </section>

      <!-- 2 · En gestión -->
      <section class="tarjeta">
        <div class="tarjeta-cab">
          <div><h2>2 · Incidencias que gestiono</h2><small>Resaltadas las que se vencen en los próximos tres días.</small></div>
          <span class="chip" :class="porVencer ? 'rojo' : 'verde'">{{ porVencer }} por vencer</span>
        </div>
        <p v-if="!enGestion.length" class="vacio">No tienes incidencias en gestión.</p>
        <article v-for="f in enGestion" :key="f.numeroreporte" class="inc gestion" :class="{ urgente: f.venceentresdias }">
          <div class="fila envolver inc-cab">
            <strong class="mono">{{ numInc(f) }}</strong>
            <span class="chip punto" :class="EST[f.estatus]?.tono">{{ EST[f.estatus]?.t }}</span>
            <span v-if="Number(f.prorrogas) > 0" class="chip borde">{{ f.prorrogas }} prórroga{{ Number(f.prorrogas) > 1 ? 's' : '' }}</span>
            <span class="vence derecha" :class="{ rojo: f.venceentresdias }">{{ venceTexto(f) }}</span>
          </div>
          <p class="peq">{{ nombreAfectado(f) }} · {{ f.narrativa }}</p>
          <small class="resolucion">Resolución estimada: {{ fecha(f.fecharesolucionvigente) }}</small>

          <div v-if="prorrogando === f.numeroreporte" class="prorroga">
            <p class="etq">Otorgar prórroga · nueva fecha y justificación</p>
            <div class="fila">
              <input v-model="prorroga.fecha" type="date" class="entrada fecha-in" :min="isoFecha(new Date())" />
              <input v-model="prorroga.justificacion" class="entrada" placeholder="Falta material de la baranda" maxlength="300" />
            </div>
            <div class="fila">
              <small class="tenue">Posterior a la fecha vigente; se numera sola (REQ-B-08).</small>
              <button class="boton verde derecha" :disabled="ocupado === f.numeroreporte" @click="accion(f, 'cerrar')"><Icono nombre="check" :tam="14" />Cerrar</button>
              <button class="boton" :disabled="ocupado === f.numeroreporte" @click="guardarProrroga(f)"><Icono nombre="prorroga" :tam="14" />Guardar prórroga</button>
            </div>
          </div>
          <div v-else class="fila inc-acciones">
            <button class="boton secundario" @click="abrirProrroga(f)"><Icono nombre="prorroga" :tam="14" />Prórroga</button>
            <button class="boton verde" :disabled="ocupado === f.numeroreporte" @click="accion(f, 'cerrar')"><Icono nombre="check" :tam="14" />Cerrar</button>
          </div>
        </article>
      </section>
    </div>

    <!-- 3 · Historial -->
    <section id="historial" class="tarjeta">
      <div class="tarjeta-cab">
        <div><h2>3 · Historial de la institución</h2><small>Incidencias gestionadas por los funcionarios de tu institución.</small></div>
        <button v-if="historial.length > historialVisible" class="boton texto" @click="historialVisible = historial.length">Ver todo <Icono nombre="flecha-der" :tam="14" /></button>
      </div>
      <div class="tabla-marco">
        <table class="tabla">
          <thead><tr><th>N.º reporte</th><th>Afecta</th><th>Severidad</th><th>Estatus</th><th>Gestionó</th><th>Validación</th><th>Cierre</th></tr></thead>
          <tbody>
            <tr v-for="f in historial.slice(0, historialVisible)" :key="f.numeroreporte">
              <td class="mono fuerte">{{ numInc(f) }}</td>
              <td>{{ f.afecta.replace(/^(Hito|Tramo): /, '') }}</td>
              <td><span class="chip punto" :class="SEV[f.severidad]?.tono">{{ SEV[f.severidad]?.t }}</span></td>
              <td><span class="chip punto" :class="EST[f.estatus]?.tono">{{ EST[f.estatus]?.t }}</span></td>
              <td>{{ f.gestor }}</td>
              <td class="tenue">{{ f.fechahoravalidacion ? `${fecha(f.fechahoravalidacion).slice(0, 5)} · ${hora(f.fechahoravalidacion)}` : '—' }}</td>
              <td class="tenue">{{ f.fechahoracierre ? `${fecha(f.fechahoracierre).slice(0, 5)} · ${hora(f.fechahoracierre)}` : '—' }}</td>
            </tr>
            <tr v-if="!historial.length"><td colspan="7" class="vacio">Sin historial.</td></tr>
          </tbody>
        </table>
      </div>
    </section>
  </template>
</template>

<style scoped>
.fecha-hoy { color: var(--tenue); font-size: 12.5px; font-weight: 600; }
.columnas { display: grid; grid-template-columns: 1fr 1fr; gap: 16px; margin-bottom: 16px; align-items: start; }
@media (max-width: 1100px) { .columnas { grid-template-columns: 1fr; } }
.inc { border: 1px solid var(--borde); border-radius: 10px; padding: 12px; margin-bottom: 10px; display: flex; flex-direction: column; gap: 6px; }
.inc-cab { gap: 7px; }
.inc-cab strong { font-size: 13px; }
.inc-cuerpo { align-items: flex-end; }
.inc-txt { flex: 1; min-width: 0; }
.inc-txt p { font-size: 12.5px; color: var(--texto-2); }
.inc-txt small { font-size: 11.5px; }
.gestion.urgente { background: #fff5f5; border-color: #f6c6c8; }
.vence { font-size: 11.5px; font-weight: 700; color: var(--tenue); }
.vence.rojo { color: var(--rojo); }
.resolucion { font-size: 11.5px; font-weight: 600; color: var(--rojo); }
.gestion:not(.urgente) .resolucion { color: var(--tenue); }
.inc-acciones { justify-content: flex-end; }
.prorroga { background: #fff; border: 1px solid var(--borde); border-radius: 10px; padding: 10px; display: flex; flex-direction: column; gap: 8px; }
.fecha-in { width: 160px; flex-shrink: 0; }
</style>
