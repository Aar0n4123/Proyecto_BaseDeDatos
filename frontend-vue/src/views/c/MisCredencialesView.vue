<script setup lang="ts">
// M-07 · Credenciales del visitante · REQ-C-08 (R: listar las propias; U: cancelar) · Autoría: Nadibeth Buiz
import { onMounted, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import TablaDatos from '@/components/TablaDatos.vue'

const filas = ref<Record<string, unknown>[]>([])
const aviso = ref<{ ok: boolean; texto: string } | null>(null)

async function cargar() {
  try {
    filas.value = (await http.get(`/c/usuarios/${sesion.usuario!.idUsuario}/credenciales`)).data
  } catch (e) {
    aviso.value = { ok: false, texto: mensajeError(e) }
  }
}

async function cancelar(codigo: unknown) {
  if (!confirm(`¿Cancelar la credencial ${codigo}? Esta acción no se puede deshacer.`)) return
  try {
    const { data } = await http.post(`/c/credenciales/${codigo}/cancelar`)
    aviso.value = { ok: true, texto: data.mensaje }
    await cargar()
  } catch (e) {
    // Si la base lo rechaza (por ejemplo, ya estaba canjeada), se muestra la regla violada.
    aviso.value = { ok: false, texto: mensajeError(e) }
  }
}

onMounted(cargar)
</script>

<template>
  <section>
    <h1>Mis credenciales</h1>
    <p class="tenue">REQ-C-08 · Una credencial «emitido» se puede cancelar; las demás se conservan para auditoría.</p>
    <p v-if="aviso" class="alerta" :class="aviso.ok ? 'exito' : 'error'">{{ aviso.texto }}</p>
    <TablaDatos :filas="filas" titulo="Mis credenciales" :columnas="[
      { clave: 'codigocredencial', titulo: 'Código' }, { clave: 'estatus', titulo: 'Estatus' },
      { clave: 'fechahoraprogramada', titulo: 'Programada', tipo: 'fechahora' },
      { clave: 'tipoobjeto', titulo: 'Tipo' }, { clave: 'objeto', titulo: 'Hito o servicio' },
      { clave: 'cantidadbeneficiarios', titulo: 'Beneficiarios', tipo: 'numero' },
      { clave: 'montoabonado', titulo: 'Monto', tipo: 'dinero' }, { clave: 'validador', titulo: 'Validador' },
      { clave: 'fechahoracanje', titulo: 'Canjeada', tipo: 'fechahora' }]">
      <template #acciones="{ fila }">
        <button v-if="fila.estatus === 'emitido'" class="boton peligro pequeno" @click="cancelar(fila.codigocredencial)">Cancelar</button>
      </template>
    </TablaDatos>
  </section>
</template>
