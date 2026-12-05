<script setup lang="ts">
// M-01 · Inicio de sesión (REQ-C-01) · Autoría: Nadibeth Buiz
// El actor elige su tipo y escribe su identificador natural y su contraseña.
// La verificación la hace la base de datos (fn_autenticar con bcrypt).
import { ref, computed } from 'vue'
import { useRouter } from 'vue-router'
import { http, mensajeError } from '@/api/http'
import { sesion, NOMBRE_ACTOR, type TipoActor } from '@/stores/sesion'

const router = useRouter()

const tipos: TipoActor[] = ['visitante', 'guia', 'comercio', 'institucion', 'funcionario']
const tipo = ref<TipoActor>('visitante')
const tipoDocumento = ref('cédula')
const id1 = ref('')
const id2 = ref('')
const clave = ref('')
const error = ref('')
const cargando = ref(false)

// Qué se le pide a cada actor (su identificador natural, sección 1.5 de la primera entrega)
const campos = computed(() => {
  switch (tipo.value) {
    case 'visitante': return { e1: 'Número de documento', p1: 'V-18765432', e2: '' }
    case 'guia': return { e1: 'Número RTN', p1: 'RTN-0100231', e2: 'Código de licencia', p2: 'LIC-DC-0451' }
    case 'comercio': return { e1: 'RIF del comercio', p1: 'J-40123456-7', e2: '' }
    case 'institucion': return { e1: 'RIF institucional', p1: 'G-20003456-1', e2: '' }
    default: return { e1: 'Cédula', p1: 'V-10234567', e2: '' }
  }
})

function elegir(t: TipoActor) {
  tipo.value = t
  id1.value = ''
  id2.value = ''
  error.value = ''
}

async function entrar() {
  error.value = ''
  cargando.value = true
  try {
    // El visitante se identifica con (tipo de documento, número): id1 = tipo, id2 = número.
    const cuerpo = tipo.value === 'visitante'
      ? { tipoActor: tipo.value, id1: tipoDocumento.value, id2: id1.value, clave: clave.value }
      : { tipoActor: tipo.value, id1: id1.value, id2: tipo.value === 'guia' ? id2.value : null, clave: clave.value }
    const { data } = await http.post('/auth/login', cuerpo)
    sesion.iniciar(data)
    router.push('/')
  } catch (e) {
    error.value = mensajeError(e)
  } finally {
    cargando.value = false
    clave.value = ''
  }
}
</script>

<template>
  <div class="fondo">
    <form class="tarjeta login" @submit.prevent="entrar">
      <div class="encabezado">
        <span class="logo">RV</span>
        <div>
          <h1>RutasVenezuela</h1>
          <p class="tenue">Plataforma de rutas turísticas y culturales</p>
        </div>
      </div>

      <p class="rotulo">¿Cómo quieres entrar?</p>
      <div class="tipos">
        <button v-for="t in tipos" :key="t" type="button" class="tipo" :class="{ activo: tipo === t }" @click="elegir(t)">
          {{ NOMBRE_ACTOR[t] }}
        </button>
      </div>

      <div v-if="tipo === 'visitante'" class="campo">
        <label>Tipo de documento</label>
        <select v-model="tipoDocumento">
          <option value="cédula">Cédula</option>
          <option value="pasaporte">Pasaporte</option>
        </select>
      </div>

      <div class="campo">
        <label>{{ campos.e1 }}</label>
        <input v-model="id1" :placeholder="campos.p1" required autocomplete="username" />
      </div>
      <div v-if="campos.e2" class="campo">
        <label>{{ campos.e2 }}</label>
        <input v-model="id2" :placeholder="campos.p2" required />
      </div>
      <div class="campo">
        <label>Contraseña</label>
        <input v-model="clave" type="password" required autocomplete="current-password" />
      </div>

      <p v-if="error" class="alerta error">{{ error }}</p>
      <button class="boton ancho" :disabled="cargando">{{ cargando ? 'Verificando…' : 'Entrar' }}</button>
      <p class="pie tenue">La contraseña se verifica dentro de la base de datos con bcrypt; nunca se guarda en texto plano.</p>
    </form>
  </div>
</template>

<style scoped>
.fondo { min-height: 100vh; display: grid; place-items: center; background: linear-gradient(135deg, #0f2a4a, #2b7bb9); padding: 20px; }
.login { width: 100%; max-width: 440px; padding: 28px; }
.encabezado { display: flex; gap: 12px; align-items: center; margin-bottom: 18px; }
.logo { width: 46px; height: 46px; border-radius: 12px; background: #2b7bb9; color: #fff; display: grid; place-items: center; font-weight: 700; font-size: 18px; }
h1 { margin: 0; font-size: 22px; color: #0f2a4a; }
.rotulo { font-weight: 600; margin: 8px 0; }
.tipos { display: flex; flex-wrap: wrap; gap: 6px; margin-bottom: 14px; }
.tipo { border: 1px solid #cfe3f2; background: #f4f9fd; color: #0f2a4a; border-radius: 999px; padding: 6px 12px; cursor: pointer; font-size: 13px; }
.tipo.activo { background: #2b7bb9; color: #fff; border-color: #2b7bb9; }
.ancho { width: 100%; margin-top: 6px; }
.pie { font-size: 12px; margin-top: 12px; text-align: center; }
</style>
