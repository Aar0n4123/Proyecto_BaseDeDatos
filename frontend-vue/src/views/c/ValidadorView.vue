<script setup lang="ts">
// M-08 · Validador de credenciales · CON-07 (a) y VA-C-01 · Autoría: Nadibeth Buiz
// 1) Consultar: ¿es auténtica y válida hoy? (no cambia nada)
// 2) Canjear en un paso: la función de la base valida estatus, día y horario, y la marca canjeada.
import { onMounted, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import TablaDatos from '@/components/TablaDatos.vue'

const codigo = ref('')
const resultado = ref<Record<string, unknown> | null>(null)
const canje = ref<{ exito: boolean; mensaje: string } | null>(null)
const error = ref('')
const delDia = ref<Record<string, unknown>[]>([])

async function cargarDelDia() {
  try {
    delDia.value = (await http.get(`/c/usuarios/${sesion.usuario!.idUsuario}/credenciales-del-dia`)).data
  } catch (e) {
    error.value = mensajeError(e)
  }
}

async function consultar() {
  error.value = ''
  canje.value = null
  resultado.value = null
  try {
    resultado.value = (await http.get(`/c/credenciales/${encodeURIComponent(codigo.value.trim())}/validar`)).data
  } catch (e) {
    error.value = mensajeError(e)
  }
}

async function canjear() {
  error.value = ''
  try {
    const { data } = await http.post(`/c/credenciales/${encodeURIComponent(codigo.value.trim())}/canjear`,
      { idUsuarioValidador: sesion.usuario!.idUsuario })
    canje.value = data
    await consultar()
    canje.value = data
    await cargarDelDia()
  } catch (e) {
    error.value = mensajeError(e)
  }
}

onMounted(cargarDelDia)
</script>

<template>
  <section>
    <h1>Validar y canjear credenciales</h1>
    <p class="tenue">CON-07 · VA-C-01 · Escribe o escanea el código de la credencial.</p>

    <form class="tarjeta fila-form" @submit.prevent="consultar">
      <input v-model="codigo" placeholder="CR-RV0000050" required style="min-width: 240px" />
      <button class="boton">Consultar</button>
    </form>

    <p v-if="error" class="alerta error">{{ error }}</p>

    <div v-if="resultado" class="tarjeta resultado" :class="resultado.validahoy ? 'ok' : 'no'">
      <h2>{{ resultado.validahoy ? 'Válida hoy' : resultado.autentica ? 'Auténtica, pero no válida hoy' : 'No es auténtica' }}</h2>
      <p>{{ resultado.motivo }}</p>
      <dl v-if="resultado.autentica">
        <dt>Visitante</dt><dd>{{ resultado.visitante }}</dd>
        <dt>{{ resultado.tipoobjeto === 'hito' ? 'Hito' : 'Servicio' }}</dt><dd>{{ resultado.objeto }}</dd>
        <dt>Programada</dt><dd>{{ String(resultado.fechahoraprogramada).replace('T', ' ') }}</dd>
        <dt>Beneficiarios</dt><dd>{{ resultado.beneficiarios }}</dd>
        <dt>Validador asignado</dt><dd>{{ resultado.validador }}</dd>
      </dl>
      <button v-if="resultado.validahoy" class="boton" @click="canjear">Canjear ahora</button>
    </div>

    <p v-if="canje" class="alerta" :class="canje.exito ? 'exito' : 'error'">{{ canje.mensaje }}</p>

    <h2>Credenciales asignadas para hoy</h2>
    <TablaDatos :filas="delDia" titulo="Credenciales del día" :columnas="[
      { clave: 'horaprogramada', titulo: 'Hora' }, { clave: 'codigocredencial', titulo: 'Código' },
      { clave: 'estatus', titulo: 'Estatus' }, { clave: 'visitante', titulo: 'Visitante' },
      { clave: 'objeto', titulo: 'Hito o servicio' }, { clave: 'cantidadbeneficiarios', titulo: 'Beneficiarios', tipo: 'numero' }]" />
  </section>
</template>

<style scoped>
.fila-form { display: flex; gap: 10px; padding: 14px; margin: 12px 0; flex-wrap: wrap; }
.resultado { padding: 16px 20px; margin: 12px 0; border-left: 5px solid; }
.resultado.ok { border-left-color: #1d7a46; }
.resultado.no { border-left-color: #c0392b; }
dl { display: grid; grid-template-columns: 160px 1fr; gap: 4px 12px; margin: 10px 0; }
dt { color: #7a8796; }
</style>
