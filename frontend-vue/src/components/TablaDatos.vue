<script setup lang="ts">
// Tabla reutilizable: búsqueda, orden por columna, paginado y exportación · Autoría: Nadibeth Buiz
// (Matriz de responsabilidades, sección 5.2: «Componentes de tablas: paginado, ordenamiento
//  por columnas y búsqueda avanzada».) Recibe las filas tal como llegan del backend.
import { computed, ref, watch } from 'vue'
import type { Columna } from '@/config/reportes'

type Fila = Record<string, unknown>

const props = withDefaults(defineProps<{
  filas: Fila[]
  columnas?: Columna[]
  titulo?: string
  porPagina?: number
  resaltar?: (f: Fila) => boolean
}>(), { porPagina: 10 })

defineSlots<{ acciones?: (p: { fila: Fila }) => unknown }>()

const busqueda = ref('')
const orden = ref<{ clave: string; asc: boolean } | null>(null)
const pagina = ref(1)
const tamano = ref(props.porPagina)

// Si no se indican columnas, se toman de la primera fila
const cols = computed<Columna[]>(() => {
  if (props.columnas?.length) return props.columnas
  const primera = props.filas[0]
  return primera ? Object.keys(primera).map((k) => ({ clave: k, titulo: k.charAt(0).toUpperCase() + k.slice(1) })) : []
})

function texto(v: unknown) {
  return v === null || v === undefined ? '' : String(v)
}

function mostrar(v: unknown, c: Columna) {
  if (v === null || v === undefined || v === '') return '—'
  switch (c.tipo) {
    case 'dinero': return Number(v).toLocaleString('es-VE', { style: 'currency', currency: 'USD' })
    case 'porcentaje': return `${Number(v).toLocaleString('es-VE')} %`
    case 'numero': return Number(v).toLocaleString('es-VE')
    case 'fecha': return new Date(String(v) + 'T00:00').toLocaleDateString('es-VE')
    case 'fechahora': return new Date(String(v)).toLocaleString('es-VE', { dateStyle: 'short', timeStyle: 'short' })
    case 'logico': return v ? 'Sí' : 'No'
    default: return typeof v === 'boolean' ? (v ? 'Sí' : 'No') : String(v)
  }
}

const filtradas = computed(() => {
  const q = busqueda.value.trim().toLowerCase()
  let r = q ? props.filas.filter((f) => cols.value.some((c) => texto(f[c.clave]).toLowerCase().includes(q))) : [...props.filas]
  if (orden.value) {
    const { clave, asc } = orden.value
    r.sort((a, b) => {
      const x = a[clave], y = b[clave]
      if (x === y) return 0
      if (x === null || x === undefined) return 1
      if (y === null || y === undefined) return -1
      const n = typeof x === 'number' && typeof y === 'number' ? x - y : texto(x).localeCompare(texto(y), 'es', { numeric: true })
      return asc ? n : -n
    })
  }
  return r
})

const totalPaginas = computed(() => Math.max(1, Math.ceil(filtradas.value.length / tamano.value)))
const visibles = computed(() => filtradas.value.slice((pagina.value - 1) * tamano.value, pagina.value * tamano.value))

watch([busqueda, tamano, () => props.filas], () => { pagina.value = 1 })

function ordenar(clave: string) {
  orden.value = orden.value?.clave === clave ? { clave, asc: !orden.value.asc } : { clave, asc: true }
}

function exportarCSV() {
  const esc = (s: string) => `"${s.replace(/"/g, '""')}"`
  const lineas = [cols.value.map((c) => esc(c.titulo)).join(';')]
  for (const f of filtradas.value) lineas.push(cols.value.map((c) => esc(texto(f[c.clave]))).join(';'))
  const blob = new Blob(['﻿' + lineas.join('\n')], { type: 'text/csv;charset=utf-8' })
  const a = document.createElement('a')
  a.href = URL.createObjectURL(blob)
  a.download = (props.titulo || 'datos').replace(/[^\wáéíóúñ -]/gi, '') + '.csv'
  a.click()
  URL.revokeObjectURL(a.href)
}

function exportarPDF() {
  // El navegador genera el PDF con «Guardar como PDF»; la hoja de estilos de impresión
  // oculta el menú y los controles y deja solo el título y la tabla.
  window.print()
}
</script>

<template>
  <div class="tabla-datos">
    <div class="controles no-imprimir">
      <input v-model="busqueda" class="buscar" placeholder="Buscar en todas las columnas…" />
      <span class="tenue">{{ filtradas.length }} de {{ filas.length }} filas</span>
      <span class="espacio"></span>
      <button class="boton secundario" @click="exportarCSV">Exportar CSV</button>
      <button class="boton" @click="exportarPDF">Exportar PDF</button>
    </div>

    <div class="desplazable">
      <table>
        <thead>
          <tr>
            <th v-for="c in cols" :key="c.clave" @click="ordenar(c.clave)" :class="{ num: c.tipo && c.tipo !== 'fecha' && c.tipo !== 'fechahora' && c.tipo !== 'logico' }">
              {{ c.titulo }}
              <span v-if="orden?.clave === c.clave">{{ orden.asc ? '▲' : '▼' }}</span>
            </th>
            <th v-if="$slots.acciones" class="no-imprimir"></th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="(f, i) in visibles" :key="i" :class="{ resaltada: resaltar?.(f) }">
            <td v-for="c in cols" :key="c.clave" :class="{ num: c.tipo && c.tipo !== 'fecha' && c.tipo !== 'fechahora' && c.tipo !== 'logico' }">
              {{ mostrar(f[c.clave], c) }}
            </td>
            <td v-if="$slots.acciones" class="no-imprimir"><slot name="acciones" :fila="f" /></td>
          </tr>
          <tr v-if="!visibles.length">
            <td :colspan="cols.length + 1" class="vacio">No hay datos para mostrar.</td>
          </tr>
        </tbody>
      </table>
    </div>

    <div class="paginado no-imprimir">
      <label>Filas por página
        <select v-model.number="tamano">
          <option :value="10">10</option><option :value="25">25</option><option :value="50">50</option><option :value="100">100</option>
        </select>
      </label>
      <span class="espacio"></span>
      <button class="boton secundario" :disabled="pagina <= 1" @click="pagina--">‹ Anterior</button>
      <span>Página {{ pagina }} de {{ totalPaginas }}</span>
      <button class="boton secundario" :disabled="pagina >= totalPaginas" @click="pagina++">Siguiente ›</button>
    </div>
  </div>
</template>

<style scoped>
.controles, .paginado { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; margin: 10px 0; font-size: 12.5px; }
.espacio { flex: 1; }
.buscar { min-width: 260px; padding: 8px 11px; border: 1px solid var(--borde-fuerte); border-radius: 8px; outline: none; }
.buscar:focus { border-color: #6d8be0; box-shadow: 0 0 0 3px rgba(30, 58, 138, .12); }
.paginado select { margin-left: 6px; padding: 4px 6px; border: 1px solid var(--borde-fuerte); border-radius: 6px; }
.desplazable { overflow-x: auto; border: 1px solid var(--borde); border-radius: 10px; background: #fff; }
table { width: 100%; border-collapse: collapse; font-size: 12.5px; }
th { background: #f8f9fc; color: var(--tenue); text-align: left; padding: 10px 12px; cursor: pointer; white-space: nowrap; user-select: none;
  font-size: 10.5px; letter-spacing: .06em; text-transform: uppercase; font-weight: 700; border-bottom: 1px solid var(--borde); }
th:hover { color: var(--primario); }
td { padding: 9px 12px; border-top: 1px solid #eef0f5; vertical-align: top; }
tbody tr:hover td { background: #fafbfe; }
tr.resaltada td { background: #fff7e6 !important; }
.num { text-align: right; font-variant-numeric: tabular-nums; }
.vacio { text-align: center; color: var(--tenue); padding: 24px; }
</style>
