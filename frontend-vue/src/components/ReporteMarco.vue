<script setup lang="ts">
// Marco común de los reportes REP-C (prototipos M-15 a M-19) · Autoría: Nadibeth Buiz
// Pastilla REP con la pregunta del negocio, fila de filtros con «Generar», indicadores, gráfico a la
// izquierda y «Datos de salida» a la derecha. «Exportar PDF» imprime la pantalla en horizontal y
// «Descargar ficha» genera la ficha técnica del reporte (fuente, filtros, roles y datos) en HTML.
import Icono from './Icono.vue'
import type { Reporte } from '@/config/reportes'
import { sesion, NOMBRE_ACTOR } from '@/stores/sesion'
import { fechaHora } from '@/lib/formato'

const props = defineProps<{
  reporte: Reporte; fuente: string; filtros: Record<string, string>; columnas: string[]; filas: (string | number)[][]; generando?: boolean
}>()
const emit = defineEmits<{ generar: [] }>()

const esc = (s: unknown) => String(s ?? '').replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]!))

function descargarFicha() {
  const r = props.reporte
  const html = `<!doctype html><html lang="es"><head><meta charset="utf-8"><title>Ficha ${esc(r.codigo.toUpperCase())}</title>
<style>body{font-family:Inter,Segoe UI,system-ui,sans-serif;color:#121a2e;margin:32px;max-width:960px}h1{font-size:20px;margin:0 0 4px}
.rep{display:inline-block;background:#e9eefb;color:#1e3a8a;font-weight:700;border-radius:6px;padding:2px 8px;font-size:12px}
dl{display:grid;grid-template-columns:180px 1fr;gap:6px 14px;font-size:13px;margin:18px 0}dt{color:#6b7385;font-weight:600}
table{border-collapse:collapse;width:100%;font-size:12px;margin-top:10px}th,td{border:1px solid #e5e8f0;padding:6px 8px;text-align:left}
th{background:#f8f9fc;text-transform:uppercase;font-size:10.5px;color:#6b7385}.pie{margin-top:18px;color:#6b7385;font-size:11px}
.franja{height:4px;background:linear-gradient(90deg,#f6c400 33%,#1f3f9a 33% 66%,#d0202c 66%);margin-bottom:18px}</style></head><body>
<div class="franja"></div><span class="rep">${esc(r.codigo.toUpperCase())}</span><h1>${esc(r.titulo)}</h1><p>${esc(r.pregunta)}</p>
<dl><dt>Módulo</dt><dd>${esc(r.modulo)} · Autoría: ${esc(r.autor)}</dd><dt>Fuente en la base</dt><dd><code>${esc(props.fuente)}</code> (06b_reportes.sql)</dd>
<dt>Roles que lo consultan</dt><dd>${esc(r.roles.map((x) => NOMBRE_ACTOR[x]).join(', '))}</dd>
<dt>Filtros aplicados</dt><dd>${esc(Object.entries(props.filtros).map(([k, v]) => `${k}: ${v || 'todos'}`).join(' · '))}</dd>
<dt>Generado por</dt><dd>${esc(sesion.usuario?.nombre)} (${esc(sesion.usuario ? NOMBRE_ACTOR[sesion.usuario.tipoActor] : '')}) · ${esc(fechaHora(new Date()))}</dd></dl>
<h2 style="font-size:14px">Datos de salida (${props.filas.length} filas)</h2>
<table><thead><tr>${props.columnas.map((c) => `<th>${esc(c)}</th>`).join('')}</tr></thead><tbody>
${props.filas.map((f) => `<tr>${f.map((v) => `<td>${esc(v)}</td>`).join('')}</tr>`).join('\n')}</tbody></table>
<p class="pie">RutasVenezuela · Grupo 5 · UCAB · Bases de Datos · NRC 17392</p></body></html>`
  const url = URL.createObjectURL(new Blob([html], { type: 'text/html;charset=utf-8' }))
  const a = document.createElement('a')
  a.href = url
  a.download = `ficha_${r.codigo}.html`
  a.click()
  setTimeout(() => URL.revokeObjectURL(url), 1000)
}

function exportarCsv() {
  const linea = (f: (string | number)[]) => f.map((v) => `"${String(v ?? '').replace(/"/g, '""')}"`).join(';')
  const csv = '﻿' + [linea(props.columnas), ...props.filas.map(linea)].join('\r\n')
  const url = URL.createObjectURL(new Blob([csv], { type: 'text/csv;charset=utf-8' }))
  const a = document.createElement('a')
  a.href = url
  a.download = `${props.reporte.codigo}.csv`
  a.click()
  setTimeout(() => URL.revokeObjectURL(url), 1000)
}
function imprimir() { window.print() }
defineExpose({ exportarCsv })
</script>

<template>
  <Teleport defer to="#acciones-barra">
    <button class="boton secundario" @click="descargarFicha"><Icono nombre="documento" :tam="14" />Descargar ficha</button>
    <button class="boton secundario" @click="exportarCsv"><Icono nombre="descargar" :tam="14" />CSV</button>
    <button class="boton secundario" @click="imprimir"><Icono nombre="descargar" :tam="14" />Exportar PDF</button>
  </Teleport>

  <div class="solo-imprimir cab-impresion">
    <strong>RutasVenezuela · {{ reporte.codigo.toUpperCase() }} · {{ reporte.titulo }}</strong>
    <span>{{ Object.entries(filtros).map(([k, v]) => `${k}: ${v || 'todos'}`).join(' · ') }} · {{ fechaHora(new Date()) }}</span>
  </div>

  <section class="tarjeta filtros-rep">
    <p class="pregunta"><span class="pastilla-rep">{{ reporte.codigo.toUpperCase() }}</span>{{ reporte.pregunta }}</p>
    <div class="fila-filtros">
      <slot name="filtros" />
      <button class="boton generar no-imprimir" :disabled="generando" @click="emit('generar')"><Icono nombre="generar" :tam="14" />{{ generando ? 'Generando…' : 'Generar' }}</button>
    </div>
  </section>

  <div class="kpis"><slot name="kpis" /></div>

  <div class="dos-col">
    <div class="pila"><slot name="grafico" /></div>
    <section class="tarjeta">
      <slot name="tabla" />
    </section>
  </div>
</template>

<style scoped>
.filtros-rep { margin-bottom: 16px; }
.pregunta { font-size: 12.5px; color: var(--texto-2); display: flex; align-items: center; gap: 8px; margin-bottom: 12px; }
.fila-filtros { display: flex; gap: 12px; align-items: flex-end; flex-wrap: wrap; }
.fila-filtros :deep(.campo) { width: 170px; }
.generar { height: 38px; }
.cab-impresion { margin-bottom: 10px; font-size: 12px; }
.cab-impresion span { display: block; color: #555; }
</style>
