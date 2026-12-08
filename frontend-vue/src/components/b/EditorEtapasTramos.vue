<script setup lang="ts">
// REQ-B-05 · Editor reutilizable de etapas (ETAPA) y tramos viales (TRANSITA) · Autoría: Aaron Rojas
// Controla orden correlativo 1..N sin huecos (RR-B-07), TiempoTraslado = 0 en etapa 1,
// exclusión hito vs. parada (RR-B-01), origen territorial en etapa 1 (RR-B-09) y continuidad nodal (RR-B-08).
import { computed, ref } from 'vue'
import { dinero } from '@/lib/formato'
import {
  claveHito, claveTramo, desnivelTexto, distanciaTexto, duracionTexto,
  indicesContinuidadRota, parseClaveHito, tieneTramosDuplicados, tonoEstadoTramo, tramosConectados,
  type EtapaForm, type HitoCat, type ParadaResumen, type TramoRed,
} from '@/lib/moduloB'
import Icono from '@/components/Icono.vue'

const props = defineProps<{
  modelValue: EtapaForm[]
  estadoRuta: string
  municipioRuta: string
  hitos: HitoCat[]
  paradas: ParadaResumen[]
  tramos: TramoRed[]
}>()

const emit = defineEmits<{ 'update:modelValue': [val: EtapaForm[]] }>()

const soloTerritorioRuta = ref(true)
const tramoSeleccionado = ref<Record<number, string>>({})
let nextUid = 1000

const mapaTramos = computed(() => {
  const m = new Map<string, TramoRed>()
  for (const t of props.tramos) m.set(claveTramo(t.codigovia, t.numerotramo), t)
  return m
})

const mapaParadas = computed(() => {
  const m = new Map<string, ParadaResumen>()
  for (const p of props.paradas) m.set(p.codigoparada, p)
  return m
})

function hitosParaEtapa(idx: number): HitoCat[] {
  const lista = props.hitos
  if (!props.estadoRuta) return lista
  if (idx === 0 && props.municipioRuta) {
    // RR-B-09: si la etapa 1 es un hito, debe pertenecer al mismo estado y municipio de la ruta.
    const exactos = lista.filter(
      (h) => h.nombreestado === props.estadoRuta && h.nombremunicipio === props.municipioRuta,
    )
    if (exactos.length) return exactos
  }
  if (soloTerritorioRuta.value) {
    const delEstado = lista.filter(
      (h) => h.nombreestado === props.estadoRuta && (!props.municipioRuta || h.nombremunicipio === props.municipioRuta),
    )
    if (delEstado.length) return delEstado
    const mismoEstado = lista.filter((h) => h.nombreestado === props.estadoRuta)
    if (mismoEstado.length) return mismoEstado
  }
  return lista
}

function tramosDisponiblesPara(etapa: EtapaForm): { tramo: TramoRed; conectado: boolean; yaUsado: boolean }[] {
  const usados = new Set(etapa.tramos.map((x) => claveTramo(x.codigoVia, x.numeroTramo)))
  const ultimo = etapa.tramos.length
    ? mapaTramos.value.get(claveTramo(etapa.tramos[etapa.tramos.length - 1]!.codigoVia, etapa.tramos[etapa.tramos.length - 1]!.numeroTramo))
    : undefined

  return props.tramos
    .map((t) => {
      const k = claveTramo(t.codigovia, t.numerotramo)
      return {
        tramo: t,
        conectado: ultimo ? tramosConectados(ultimo, t) : true,
        yaUsado: usados.has(k),
      }
    })
    .sort((a, b) => {
      if (a.yaUsado !== b.yaUsado) return a.yaUsado ? 1 : -1
      if (a.conectado !== b.conectado) return a.conectado ? -1 : 1
      return `${a.tramo.codigovia}-${a.tramo.numerotramo}`.localeCompare(`${b.tramo.codigovia}-${b.tramo.numerotramo}`, 'es', { numeric: true })
    })
}

function clonar(): EtapaForm[] {
  return props.modelValue.map((e, i) => ({
    ...e,
    tiempoTraslado: i === 0 ? 0 : Math.max(0, Number(e.tiempoTraslado) || 0),
    tiempoPermanencia: Math.max(0, Number(e.tiempoPermanencia) || 0),
    tramos: e.tramos.map((t) => ({ ...t })),
  }))
}

function emitir(lista: EtapaForm[]) {
  if (lista.length > 0) lista[0]!.tiempoTraslado = 0
  emit('update:modelValue', lista)
}

function agregarEtapa() {
  const lista = clonar()
  const idx = lista.length
  const hDispo = hitosParaEtapa(idx)
  lista.push({
    uid: ++nextUid,
    tipoPunto: 'hito',
    hitoClave: hDispo[0] ? claveHito(hDispo[0]) : '',
    codigoParada: '',
    tiempoTraslado: idx === 0 ? 0 : 15,
    tiempoPermanencia: 25,
    tramos: [],
  })
  emitir(lista)
}

function eliminarEtapa(idx: number) {
  const lista = clonar()
  lista.splice(idx, 1)
  emitir(lista)
}

function moverEtapa(idx: number, delta: -1 | 1) {
  const destino = idx + delta
  if (destino < 0 || destino >= props.modelValue.length) return
  const lista = clonar()
  const [item] = lista.splice(idx, 1)
  lista.splice(destino, 0, item!)
  emitir(lista)
}

function cambiarTipo(idx: number, tipo: 'hito' | 'parada') {
  const lista = clonar()
  const e = lista[idx]!
  e.tipoPunto = tipo
  if (tipo === 'hito') {
    e.codigoParada = ''
    if (!e.hitoClave) {
      const hDispo = hitosParaEtapa(idx)
      if (hDispo[0]) e.hitoClave = claveHito(hDispo[0])
    }
  } else {
    e.hitoClave = ''
    if (!e.codigoParada && props.paradas[0]) {
      e.codigoParada = props.paradas[0].codigoparada
    }
  }
  emitir(lista)
}

function actualizarCampo<K extends keyof EtapaForm>(idx: number, campo: K, valor: EtapaForm[K]) {
  const lista = clonar()
  lista[idx]![campo] = valor
  emitir(lista)
}

function agregarTramo(idx: number) {
  const etapa = props.modelValue[idx]!
  const k = tramoSeleccionado.value[etapa.uid]
  if (!k) return
  const [codigoVia, numStr] = k.split('|')
  const numeroTramo = Number(numStr)
  if (!codigoVia || !Number.isFinite(numeroTramo)) return

  const lista = clonar()
  lista[idx]!.tramos.push({ codigoVia, numeroTramo })
  tramoSeleccionado.value[etapa.uid] = ''
  emitir(lista)
}

function quitarTramo(idx: number, tIdx: number) {
  const lista = clonar()
  lista[idx]!.tramos.splice(tIdx, 1)
  emitir(lista)
}

function moverTramo(idx: number, tIdx: number, delta: -1 | 1) {
  const etapa = props.modelValue[idx]!
  const destino = tIdx + delta
  if (destino < 0 || destino >= etapa.tramos.length) return
  const lista = clonar()
  const [item] = lista[idx]!.tramos.splice(tIdx, 1)
  lista[idx]!.tramos.splice(destino, 0, item!)
  emitir(lista)
}

function origenEtapa1Valido(e: EtapaForm): boolean {
  if (e.tipoPunto !== 'hito' || !e.hitoClave || !props.estadoRuta || !props.municipioRuta) return true
  const h = parseClaveHito(e.hitoClave)
  if (!h) return false
  return h.estado === props.estadoRuta && h.municipio === props.municipioRuta
}

const vistaPrevia = computed(() => {
  let tiempo = 0
  let distancia = 0
  let desnivel = 0
  let costo = 0
  for (let i = 0; i < props.modelValue.length; i++) {
    const e = props.modelValue[i]!
    tiempo += (i === 0 ? 0 : Number(e.tiempoTraslado) || 0) + (Number(e.tiempoPermanencia) || 0)
    if (e.tipoPunto === 'parada' && e.codigoParada) {
      costo += Number(mapaParadas.value.get(e.codigoParada)?.tarifabasica ?? 0)
    }
    for (const tr of e.tramos) {
      const info = mapaTramos.value.get(claveTramo(tr.codigoVia, tr.numeroTramo))
      if (info) {
        distancia += Number(info.longitud ?? 0)
        desnivel += Number(info.desnivel ?? 0)
      }
    }
  }
  return { tiempo, distancia, desnivel, costo }
})
</script>

<template>
  <div class="pila editor-etapas">
    <div class="fila entre envolver barra-editor">
      <div class="fila envolver">
        <h3>Etapas e itinerario ({{ modelValue.length }})</h3>
        <span class="chip azul"><Icono nombre="reloj" :tam="11" />{{ duracionTexto(vistaPrevia.tiempo) }}</span>
        <span class="chip verde"><Icono nombre="tramo" :tam="11" />{{ distanciaTexto(vistaPrevia.distancia) }}</span>
        <span class="chip cielo"><Icono nombre="montana" :tam="11" />{{ desnivelTexto(vistaPrevia.desnivel) }}</span>
        <span class="chip oro"><Icono nombre="dinero" :tam="11" />{{ dinero(vistaPrevia.costo) }}</span>
      </div>
      <div class="fila envolver">
        <label class="casilla mini">
          <input v-model="soloTerritorioRuta" type="checkbox" />Filtrar hitos por territorio de la ruta
        </label>
        <button type="button" class="boton secundario peq-btn" @click="agregarEtapa">
          <Icono nombre="mas" :tam="14" />Agregar etapa
        </button>
      </div>
    </div>

    <p v-if="!modelValue.length" class="aviso alerta">
      <Icono nombre="incidencia" :tam="15" />
      <span>RR-B-04 exige al menos <b>2 etapas</b> por ruta. Agrega la primera etapa con el botón superior.</span>
    </p>

    <div v-for="(etapa, idx) in modelValue" :key="etapa.uid" class="etapa-card">
      <div class="fila entre envolver cab-etapa">
        <div class="fila">
          <span class="orden-badge">{{ idx + 1 }}</span>
          <div class="segmento mini-seg">
            <button type="button" :class="{ activo: etapa.tipoPunto === 'hito' }" @click="cambiarTipo(idx, 'hito')">Hito</button>
            <button type="button" :class="{ activo: etapa.tipoPunto === 'parada' }" @click="cambiarTipo(idx, 'parada')">Parada</button>
          </div>
          <span v-if="idx === 0" class="chip borde">Inicio de ruta (traslado = 0 · RR-B-07)</span>
        </div>
        <div class="fila acc-etapa">
          <button type="button" class="boton texto icono" title="Subir etapa" :disabled="idx === 0" @click="moverEtapa(idx, -1)">▲</button>
          <button type="button" class="boton texto icono" title="Bajar etapa" :disabled="idx === modelValue.length - 1" @click="moverEtapa(idx, 1)">▼</button>
          <button type="button" class="boton peligro peq-btn" title="Eliminar etapa" @click="eliminarEtapa(idx)">
            <Icono nombre="borrar" :tam="13" />
          </button>
        </div>
      </div>

      <div class="campos-etapa">
        <div v-if="etapa.tipoPunto === 'hito'" class="campo punto-campo">
          <label>Hito turístico <span class="req">*</span></label>
          <select :value="etapa.hitoClave" @change="actualizarCampo(idx, 'hitoClave', ($event.target as HTMLSelectElement).value)">
            <option value="">Selecciona un hito…</option>
            <option v-for="h in hitosParaEtapa(idx)" :key="claveHito(h)" :value="claveHito(h)">
              {{ h.nombrehito }} · {{ h.nombreparroquia }} ({{ h.nombremunicipio }}, {{ h.nombreestado }}) [{{ h.estadooperativo }}]
            </option>
          </select>
          <span v-if="idx === 0 && !origenEtapa1Valido(etapa)" class="err-linea">
            RR-B-09: el hito de la etapa 1 debe pertenecer a {{ municipioRuta }}, {{ estadoRuta }}.
          </span>
        </div>

        <div v-else class="campo punto-campo">
          <label>Parada de transporte <span class="req">*</span></label>
          <select :value="etapa.codigoParada" @change="actualizarCampo(idx, 'codigoParada', ($event.target as HTMLSelectElement).value)">
            <option value="">Selecciona una parada…</option>
            <option v-for="p in paradas" :key="p.codigoparada" :value="p.codigoparada">
              {{ p.codigoparada }} · {{ p.nombre }} ({{ p.modalidad }} · {{ dinero(p.tarifabasica) }} · {{ p.estadooperativo }})
            </option>
          </select>
        </div>

        <div class="campo">
          <label>Traslado (min)</label>
          <input type="number" min="0" :disabled="idx === 0"
                 :value="idx === 0 ? 0 : etapa.tiempoTraslado"
                 @input="actualizarCampo(idx, 'tiempoTraslado', Math.max(0, Number(($event.target as HTMLInputElement).value) || 0))" />
        </div>

        <div class="campo">
          <label>Permanencia (min)</label>
          <input type="number" min="0"
                 :value="etapa.tiempoPermanencia"
                 @input="actualizarCampo(idx, 'tiempoPermanencia', Math.max(0, Number(($event.target as HTMLInputElement).value) || 0))" />
        </div>
      </div>

      <!-- Sección TRANSITA (tramos viales de esta etapa) -->
      <div class="bloque-transita">
        <div class="fila entre envolver">
          <small class="etq-sub">Tramos viales transitados (TRANSITA · {{ etapa.tramos.length }})</small>
          <span v-if="indicesContinuidadRota(etapa.tramos, mapaTramos).length" class="chip rojo">
            RR-B-08: discontinuidad en secuencia {{ indicesContinuidadRota(etapa.tramos, mapaTramos).map((x) => x + 1).join(', ') }}
          </span>
          <span v-else-if="tieneTramosDuplicados(etapa.tramos)" class="chip rojo">
            Tramo duplicado en la misma etapa
          </span>
          <span v-else-if="etapa.tramos.length > 1" class="chip verde">Continuidad nodal RR-B-08 OK</span>
        </div>

        <div v-if="etapa.tramos.length" class="lista-tramos">
          <div v-for="(tr, tIdx) in etapa.tramos" :key="`${tr.codigoVia}-${tr.numeroTramo}-${tIdx}`"
               class="fila entre envolver tramo-fila"
               :class="{ roto: indicesContinuidadRota(etapa.tramos, mapaTramos).includes(tIdx) }">
            <div class="fila envolver">
              <span class="chip borde mono">Sec. {{ tIdx + 1 }}</span>
              <strong class="peq">{{ tr.codigoVia }} #{{ tr.numeroTramo }}</strong>
              <template v-if="mapaTramos.get(claveTramo(tr.codigoVia, tr.numeroTramo)) as TramoRed | undefined">
                <span class="peq tenue">{{ mapaTramos.get(claveTramo(tr.codigoVia, tr.numeroTramo))!.nombrevia }}</span>
                <span class="chip cielo mono">
                  {{ mapaTramos.get(claveTramo(tr.codigoVia, tr.numeroTramo))!.codigonodoinicio }} ↔ {{ mapaTramos.get(claveTramo(tr.codigoVia, tr.numeroTramo))!.codigonodofin }}
                </span>
                <span class="mini tenue">{{ distanciaTexto(mapaTramos.get(claveTramo(tr.codigoVia, tr.numeroTramo))!.longitud) }}</span>
                <span class="chip punto" :class="tonoEstadoTramo(mapaTramos.get(claveTramo(tr.codigoVia, tr.numeroTramo))!.estadooperativo)">
                  {{ mapaTramos.get(claveTramo(tr.codigoVia, tr.numeroTramo))!.estadooperativo }}
                </span>
              </template>
            </div>
            <div class="fila acc-etapa">
              <button type="button" class="boton texto icono mini-btn" :disabled="tIdx === 0" @click="moverTramo(idx, tIdx, -1)">▲</button>
              <button type="button" class="boton texto icono mini-btn" :disabled="tIdx === etapa.tramos.length - 1" @click="moverTramo(idx, tIdx, 1)">▼</button>
              <button type="button" class="boton texto icono mini-btn" title="Quitar tramo" @click="quitarTramo(idx, tIdx)">
                <Icono nombre="x" :tam="13" />
              </button>
            </div>
          </div>
        </div>

        <div class="fila agregar-tramo">
          <select v-model="tramoSeleccionado[etapa.uid]" class="entrada sel-tramo">
            <option value="">+ Seleccionar tramo vial para agregar a la etapa…</option>
            <option v-for="op in tramosDisponiblesPara(etapa)" :key="claveTramo(op.tramo.codigovia, op.tramo.numerotramo)"
                    :value="claveTramo(op.tramo.codigovia, op.tramo.numerotramo)"
                    :disabled="op.yaUsado">
              {{ op.conectado && etapa.tramos.length ? '✓ Conectado · ' : '' }}{{ op.tramo.codigovia }} #{{ op.tramo.numerotramo }} · {{ op.tramo.nombrevia }} ({{ op.tramo.codigonodoinicio }} ↔ {{ op.tramo.codigonodofin }} · {{ op.tramo.longitud }} m · {{ op.tramo.estadooperativo }})
            </option>
          </select>
          <button type="button" class="boton secundario peq-btn" :disabled="!tramoSeleccionado[etapa.uid]" @click="agregarTramo(idx)">
            <Icono nombre="mas" :tam="13" />Añadir tramo
          </button>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.barra-editor { padding: 10px 12px; background: #f8f9fc; border: 1px solid var(--borde); border-radius: 10px; }
.etapa-card { border: 1px solid var(--borde-fuerte); border-radius: 10px; padding: 12px; background: #fff; display: flex; flex-direction: column; gap: 10px; }
.orden-badge { width: 24px; height: 24px; border-radius: 50%; background: var(--primario); color: #fff; font-weight: 700; font-size: 12px; display: grid; place-items: center; }
.mini-seg button { padding: 3px 10px; font-size: 12px; }
.acc-etapa { gap: 4px; }
.peq-btn { padding: 5px 10px; font-size: 12px; }
.mini-btn { padding: 3px 6px; font-size: 11px; }
.campos-etapa { display: grid; grid-template-columns: minmax(220px, 2fr) 120px 130px; gap: 10px; align-items: start; }
.err-linea { font-size: 11.5px; color: var(--rojo); font-weight: 600; }
.bloque-transita { background: #f8f9fc; border: 1px solid var(--borde); border-radius: 8px; padding: 9px 10px; display: flex; flex-direction: column; gap: 8px; }
.etq-sub { font-size: 11px; text-transform: uppercase; letter-spacing: .05em; color: var(--tenue); font-weight: 700; }
.lista-tramos { display: flex; flex-direction: column; gap: 5px; }
.tramo-fila { padding: 6px 8px; background: #fff; border: 1px solid var(--borde); border-radius: 7px; }
.tramo-fila.roto { border-color: #f2a2a5; background: #fff5f5; }
.agregar-tramo { gap: 8px; }
.sel-tramo { flex: 1; padding: 6px 9px; font-size: 12.5px; }
@media (max-width: 720px) { .campos-etapa { grid-template-columns: 1fr; } }
</style>
