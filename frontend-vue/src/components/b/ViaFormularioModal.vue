<script setup lang="ts">
// M-38 (REQ-B-01) · Crear / Editar Vía (B-07) con tramos iniciales transaccionales (RR-B-05 a/b) · Autoría: Aaron Rojas
import { computed, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { avisar } from '@/stores/ui'
import { numero } from '@/lib/formato'
import {
  desnivelTexto, haversineMetros,
  type CatalogosB, type NodoVial, type ViaResumen,
} from '@/lib/moduloB'
import Modal from '@/components/Modal.vue'
import Icono from '@/components/Icono.vue'

interface TramoInicialForm {
  uid: number
  numeroTramo: number
  longitud: number
  estadoOperativo: string
  trazado: string
  condicionTerreno: string
  codigoNodoInicio: string
  codigoNodoFin: string
  modosPermitidos: string[]
}

const props = defineProps<{
  viaEditar?: ViaResumen | null
  catalogos: CatalogosB | null
  nodos: NodoVial[]
}>()

const emit = defineEmits<{
  cerrar: []
  guardado: [codigoVia: string]
}>()

const esEdicion = computed(() => !!props.viaEditar)
const guardando = ref(false)
const errorForm = ref('')
let seqUid = 1

const tiposVia = computed(() => props.catalogos?.tiposVia ?? ['calle', 'avenida', 'bulevar', 'caminería', 'sendero', 'puente'])
const estadosTramo = computed(() => props.catalogos?.estadosTramo ?? ['habilitado', 'cierre parcial', 'cierre total'])
const trazadosTramo = computed(() => props.catalogos?.trazadosTramo ?? ['a nivel', 'rampa', 'escalinata', 'elevado'])
const modosTransporte = computed(() => props.catalogos?.modosTransporte ?? ['a pie', 'bicicleta', 'transporte público', 'vehículo adaptado'])

const mapaNodos = computed(() => {
  const m = new Map<string, NodoVial>()
  for (const n of props.nodos) m.set(n.codigonodo, n)
  return m
})

function crearTramoInicial(num: number): TramoInicialForm {
  const n1 = props.nodos[0]?.codigonodo ?? ''
  const n2 = props.nodos[1]?.codigonodo ?? ''
  return {
    uid: seqUid++,
    numeroTramo: num,
    longitud: 250,
    estadoOperativo: 'habilitado',
    trazado: 'a nivel',
    condicionTerreno: 'Asfalto en buen estado',
    codigoNodoInicio: n1,
    codigoNodoFin: n2,
    modosPermitidos: ['a pie'],
  }
}

const form = reactive({
  codigoVia: props.viaEditar?.codigovia ?? '',
  nombre: props.viaEditar?.nombre ?? '',
  tipo: props.viaEditar?.tipo ?? tiposVia.value[0] ?? 'calle',
  tramos: props.viaEditar ? [] as TramoInicialForm[] : [crearTramoInicial(1)],
})

function agregarTramo() {
  const ultimo = form.tramos[form.tramos.length - 1]
  const sigNum = ultimo ? ultimo.numeroTramo + 1 : 1
  const nuevo = crearTramoInicial(sigNum)
  if (ultimo?.codigoNodoFin) {
    nuevo.codigoNodoInicio = ultimo.codigoNodoFin
    const otro = props.nodos.find((n) => n.codigonodo !== ultimo.codigoNodoFin)
    nuevo.codigoNodoFin = otro?.codigonodo ?? ''
  }
  form.tramos.push(nuevo)
}

function quitarTramo(uid: number) {
  if (form.tramos.length <= 1) return
  form.tramos = form.tramos.filter((t) => t.uid !== uid)
}

function sugerirLongitud(t: TramoInicialForm) {
  const ni = mapaNodos.value.get(t.codigoNodoInicio)
  const nf = mapaNodos.value.get(t.codigoNodoFin)
  if (!ni || !nf || ni.codigonodo === nf.codigonodo) return
  const d = haversineMetros(Number(ni.latitud), Number(ni.longitud), Number(nf.latitud), Number(nf.longitud))
  if (d > 0) t.longitud = d
}

function metricasTramo(t: TramoInicialForm) {
  const ni = mapaNodos.value.get(t.codigoNodoInicio)
  const nf = mapaNodos.value.get(t.codigoNodoFin)
  if (!ni || !nf) return null
  const desnivel = Number(nf.elevacion) - Number(ni.elevacion)
  const pendiente = t.longitud > 0 ? (desnivel / t.longitud) * 100 : null
  return { desnivel, pendiente }
}

const reglas = computed(() => {
  const base = [
    { cod: 'PK', texto: 'Código y nombre de vía completos', ok: form.codigoVia.trim().length > 0 && form.nombre.trim().length > 0 },
  ]
  if (esEdicion.value) return base
  return [
    ...base,
    { cod: 'RR-B-05a', texto: 'Al menos 1 tramo inicial en la vía', ok: form.tramos.length >= 1 },
    {
      cod: 'RR-B-05b',
      texto: 'Cada tramo tiene ≥ 1 modo de transporte permitido',
      ok: form.tramos.length > 0 && form.tramos.every((t) => t.modosPermitidos.length >= 1),
    },
    {
      cod: 'RR-B-06',
      texto: 'Nodos inicio ≠ fin y longitud > 0 en cada tramo',
      ok: form.tramos.length > 0 && form.tramos.every(
        (t) => !!t.codigoNodoInicio && !!t.codigoNodoFin && t.codigoNodoInicio !== t.codigoNodoFin && Number(t.longitud) > 0 && !!t.condicionTerreno.trim(),
      ),
    },
  ]
})

const valido = computed(() => reglas.value.every((r) => r.ok))

async function guardar() {
  if (!valido.value) return
  guardando.value = true
  errorForm.value = ''
  const cod = form.codigoVia.trim().toUpperCase()
  try {
    if (esEdicion.value) {
      const resp = await http.put(`/b/red-vial/vias/${encodeURIComponent(cod)}`, {
        codigoVia: cod,
        nombre: form.nombre.trim(),
        tipo: form.tipo,
        tramos: null,
      })
      avisar(resp.data?.mensaje ?? `Vía ${cod} actualizada.`)
    } else {
      const resp = await http.post('/b/red-vial/vias', {
        codigoVia: cod,
        nombre: form.nombre.trim(),
        tipo: form.tipo,
        tramos: form.tramos.map((t, idx) => ({
          codigoVia: cod,
          numeroTramo: t.numeroTramo || idx + 1,
          longitud: Number(t.longitud),
          estadoOperativo: t.estadoOperativo,
          trazado: t.trazado,
          condicionTerreno: t.condicionTerreno.trim(),
          codigoNodoInicio: t.codigoNodoInicio,
          codigoNodoFin: t.codigoNodoFin,
          modosPermitidos: t.modosPermitidos,
        })),
      })
      avisar(resp.data?.mensaje ?? `Vía ${cod} creada con éxito.`)
    }
    emit('guardado', cod)
  } catch (e) {
    errorForm.value = mensajeError(e)
  } finally {
    guardando.value = false
  }
}
</script>

<template>
  <Modal
    :ancho="esEdicion ? 560 : 880"
    :titulo="esEdicion ? `Editar vía ${form.codigoVia}` : 'Nueva vía con tramos iniciales (REQ-B-01 · M-38)'"
    :subtitulo="esEdicion ? 'Actualiza el nombre y tipo de la vía (sus tramos se gestionan en la pestaña Tramos)' : 'Alta transaccional: incluye ≥ 1 tramo y ≥ 1 modo permitido para cumplir RR-B-05 a/b'"
    @cerrar="emit('cerrar')"
  >
    <div class="pila">
      <p v-if="errorForm" class="aviso error" role="alert">
        <Icono nombre="incidencia" :tam="16" /><span>{{ errorForm }}</span>
      </p>

      <div class="fila-campos">
        <div class="campo">
          <label>Código de vía <span class="req">*</span></label>
          <input
            v-model="form.codigoVia"
            :disabled="esEdicion"
            maxlength="20"
            placeholder="Ej. VIA-CCS-10"
            class="mono"
            required
          />
        </div>

        <div class="campo">
          <label>Tipo de vía <span class="req">*</span></label>
          <select v-model="form.tipo" required>
            <option v-for="t in tiposVia" :key="t" :value="t">{{ t }}</option>
          </select>
        </div>
      </div>

      <div class="campo">
        <label>Nombre de la vía <span class="req">*</span></label>
        <input v-model="form.nombre" maxlength="120" placeholder="Ej. Bulevar de Sabana Grande" required />
      </div>

      <!-- Tramos iniciales obligatorios al crear (RR-B-05 a/b) -->
      <template v-if="!esEdicion">
        <div class="separador" />
        <div class="fila entre">
          <div>
            <h3>Tramo(s) inicial(es) de la vía <span class="req">*</span></h3>
            <small class="tenue">PostgreSQL exige al menos 1 tramo por vía (<code>RR-B-05 a</code>) y 1 modo permitido por tramo (<code>RR-B-05 b</code>).</small>
          </div>
          <button type="button" class="boton secundario" :disabled="nodos.length < 2" @click="agregarTramo">
            <Icono nombre="mas" :tam="14" />Añadir tramo
          </button>
        </div>

        <p v-if="nodos.length < 2" class="aviso alerta">
          <Icono nombre="incidencia" :tam="16" />
          <span>Se requieren al menos 2 nodos viales registrados para crear un tramo. Registra los nodos primero en la pestaña «Nodos viales».</span>
        </p>

        <div v-for="(t, i) in form.tramos" :key="t.uid" class="tramo-card pila">
          <div class="fila entre">
            <div class="fila">
              <span class="pastilla-rep">Tramo #{{ t.numeroTramo }}</span>
              <span v-if="metricasTramo(t)" class="chip azul">
                Desnivel: {{ desnivelTexto(metricasTramo(t)!.desnivel) }}
                <template v-if="metricasTramo(t)!.pendiente !== null">
                  · Pendiente: {{ numero(metricasTramo(t)!.pendiente, 2) }}%
                </template>
              </span>
            </div>
            <div class="fila">
              <button
                type="button"
                class="boton secundario peq-btn"
                title="Estimar longitud Haversine entre los nodos seleccionados"
                :disabled="!t.codigoNodoInicio || !t.codigoNodoFin || t.codigoNodoInicio === t.codigoNodoFin"
                @click="sugerirLongitud(t)"
              >
                <Icono nombre="ubicacion" :tam="13" />Estimar longitud
              </button>
              <button
                v-if="form.tramos.length > 1"
                type="button"
                class="boton peligro peq-btn"
                title="Quitar tramo"
                @click="quitarTramo(t.uid)"
              >
                <Icono nombre="borrar" :tam="13" />
              </button>
            </div>
          </div>

          <div class="fila-campos">
            <div class="campo">
              <label>Nº Tramo <span class="req">*</span></label>
              <input v-model.number="t.numeroTramo" type="number" min="1" required />
            </div>

            <div class="campo">
              <label>Nodo inicio <span class="req">*</span></label>
              <select v-model="t.codigoNodoInicio" required>
                <option value="" disabled>Selecciona nodo…</option>
                <option v-for="n in nodos" :key="n.codigonodo" :value="n.codigonodo">
                  {{ n.codigonodo }} ({{ numero(n.elevacion, 1) }} msnm)
                </option>
              </select>
            </div>

            <div class="campo">
              <label>Nodo fin <span class="req">*</span></label>
              <select v-model="t.codigoNodoFin" required>
                <option value="" disabled>Selecciona nodo…</option>
                <option v-for="n in nodos" :key="n.codigonodo" :value="n.codigonodo">
                  {{ n.codigonodo }} ({{ numero(n.elevacion, 1) }} msnm)
                </option>
              </select>
            </div>

            <div class="campo">
              <label>Longitud (m) <span class="req">*</span></label>
              <input v-model.number="t.longitud" type="number" step="0.01" min="0.01" required />
            </div>
          </div>

          <div class="fila-campos">
            <div class="campo">
              <label>Estado operativo <span class="req">*</span></label>
              <select v-model="t.estadoOperativo" required>
                <option v-for="e in estadosTramo" :key="e" :value="e">{{ e }}</option>
              </select>
            </div>

            <div class="campo">
              <label>Trazado <span class="req">*</span></label>
              <select v-model="t.trazado" required>
                <option v-for="tr in trazadosTramo" :key="tr" :value="tr">{{ tr }}</option>
              </select>
            </div>

            <div class="campo">
              <label>Condición del terreno <span class="req">*</span></label>
              <input v-model="t.condicionTerreno" maxlength="60" placeholder="Ej. Adoquín peatonal, asfalto, tierra" required />
            </div>
          </div>

          <div class="campo">
            <label>Modos permitidos (tramo {{ i + 1 }}) <span class="req">*</span></label>
            <div class="fila envolver checks">
              <label v-for="m in modosTransporte" :key="m" class="casilla">
                <input v-model="t.modosPermitidos" type="checkbox" :value="m" />
                {{ m }}
              </label>
            </div>
          </div>
        </div>
      </template>

      <section class="reglas-box">
        <span class="etq">Verificación previa de reglas del modelo (PostgreSQL <code>SET CONSTRAINTS ALL IMMEDIATE</code>)</span>
        <ul class="reglas">
          <li v-for="r in reglas" :key="r.cod" :class="{ ok: r.ok }">
            <span class="ico-r"><Icono :nombre="r.ok ? 'check' : 'x'" :tam="11" :grosor="3" /></span>
            <b>{{ r.cod }}</b> {{ r.texto }}
          </li>
        </ul>
      </section>
    </div>

    <template #pie>
      <button type="button" class="boton secundario" :disabled="guardando" @click="emit('cerrar')">Cancelar</button>
      <button type="button" class="boton" :disabled="guardando || !valido" @click="guardar">
        <Icono nombre="check" :tam="15" />{{ guardando ? 'Guardando…' : esEdicion ? 'Guardar cambios' : 'Crear vía' }}
      </button>
    </template>
  </Modal>
</template>

<style scoped>
.tramo-card { padding: 12px; border: 1px solid var(--borde); border-radius: 10px; background: #f8f9fc; }
.checks { gap: 10px 16px; }
.peq-btn { padding: 5px 9px; font-size: 11.5px; }
.reglas-box { padding: 10px 12px; border: 1px solid var(--borde); border-radius: 10px; background: #fafbfe; }
.reglas { list-style: none; padding: 0; margin: 8px 0 0; display: grid; grid-template-columns: repeat(auto-fit, minmax(240px, 1fr)); gap: 6px 12px; font-size: 12px; color: var(--tenue); }
.reglas li { display: flex; align-items: center; gap: 7px; }
.ico-r { width: 16px; height: 16px; border-radius: 50%; display: grid; place-items: center; color: #fff; background: #dc2626; flex-shrink: 0; }
.reglas li.ok .ico-r { background: #16a34a; }
.reglas li.ok { color: var(--texto-2); }
.reglas b { color: var(--texto); }
</style>
