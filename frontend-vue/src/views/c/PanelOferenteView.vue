<script setup lang="ts">
// M-05 · Panel del oferente: ficha, indicadores, servicios y experiencias que promueve · Autoría: Nadibeth Buiz
// Representa REQ-C-04 (R ficha del comercio), REQ-C-06 (CRUD de servicios) y REQ-C-07 (R experiencias).
// El mismo panel sirve al guía y a la institución (esta última sin la columna de experiencias).
import { computed, onMounted, ref } from 'vue'
import { RouterLink } from 'vue-router'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { dinero, fecha, numero } from '@/lib/formato'
import Icono from '@/components/Icono.vue'
import Kpi from '@/components/Kpi.vue'
import ServiciosTabla from '@/components/ServiciosTabla.vue'
import MiniPaisaje from '@/components/MiniPaisaje.vue'

const panel = ref<Record<string, any> | null>(null)
const experiencias = ref<Record<string, any>[]>([])
const error = ref('')
const tabla = ref<InstanceType<typeof ServiciosTabla> | null>(null)

async function cargar() {
  const id = sesion.usuario!.idUsuario
  try {
    panel.value = (await http.get(`/c/oferentes/${id}/panel`)).data
    if (panel.value?.tipo !== 'institucion') experiencias.value = (await http.get(`/c/oferentes/${id}/experiencias`)).data
  } catch (e) {
    error.value = mensajeError(e)
  }
}
onMounted(cargar)

const f = computed(() => panel.value?.ficha ?? {})
const k = computed(() => panel.value?.kpis ?? {})
const tipo = computed(() => panel.value?.tipo as string | undefined)
const variacion = computed(() => {
  const a = Number(k.value.abonadomes), b = Number(k.value.abonadomesanterior)
  if (!b) return ''
  const v = ((a - b) / b) * 100
  return `${v >= 0 ? '+' : ''}${v.toFixed(0)} %`
})
const nombre = computed(() => tipo.value === 'comercio' ? f.value.razonsocial : tipo.value === 'guia' ? `${f.value.nombres} ${f.value.apellidos}` : f.value.denominacionoficial)
const TONO: Record<string, string> = { vigente: 'verde', próxima: 'azul', vencida: '' }
const ETQ: Record<string, string> = { vigente: 'Vigente', próxima: 'Programada', vencida: 'Vencida' }
</script>

<template>
  <Teleport defer to="#acciones-barra">
    <RouterLink v-if="tipo !== 'institucion'" to="/c/validador" class="boton oro"><Icono nombre="validar" :tam="15" />Validar credenciales</RouterLink>
    <RouterLink v-else to="/c/funcionarios" class="boton"><Icono nombre="funcionarios" :tam="15" />Funcionarios</RouterLink>
  </Teleport>

  <p v-if="error" class="aviso error">{{ error }}</p>
  <template v-else-if="panel">
    <!-- Ficha -->
    <section class="tarjeta ficha">
      <MiniPaisaje class="mini-foto" />
      <div class="ficha-txt">
        <div class="fila envolver">
          <h2 class="ficha-nombre">{{ nombre }}</h2>
          <span class="chip verde punto">Activo</span>
        </div>
        <p v-if="tipo === 'comercio'" class="peq tenue">
          RIF {{ f.rifcomercio }} · <span class="cap">{{ f.categoriacomercial }}</span> · Aforo {{ f.aforo }} · Permiso sanitario {{ f.numeropermisosanitario }} ·
          Atención {{ f.horaapertura }} a {{ f.horacierre }} · Cuenta •••• {{ f.cuentaultimos4 }}
        </p>
        <p v-else-if="tipo === 'guia'" class="peq tenue">
          {{ f.numerortn }} · {{ f.codigolicencia }} · {{ f.acreditacion }} · {{ f.aniostrayectoria }} años · {{ dinero(f.tarifahoraria) }}/h · Zona {{ f.municipiozona }}, {{ f.estadozona }}
        </p>
        <p v-else class="peq tenue">
          RIF {{ f.rifinstitucion }} · Nivel {{ f.nivelterritorial }} · {{ f.decretoadscripcion }} · Enlace: {{ f.enlace }}
        </p>
      </div>
      <RouterLink to="/c/mi-ficha" class="boton secundario derecha"><Icono nombre="editar" :tam="14" />Editar ficha</RouterLink>
    </section>

    <!-- Indicadores -->
    <div class="kpis">
      <Kpi icono="servicios" tono="azul" :valor="numero(k.servicios)" etiqueta="Servicios publicados" />
      <Kpi v-if="tipo !== 'institucion'" icono="experiencia" tono="naranja" :valor="numero(k.experiencias)"
           :etiqueta="tipo === 'guia' ? 'Experiencias que dirige' : 'Experiencias que promueve'" />
      <Kpi v-if="tipo !== 'institucion'" icono="validar" tono="verde" :valor="numero(k.porvalidarhoy)" etiqueta="Por validar hoy"
           :chip="`${k.canjeadashoy} canjeadas`" chip-tono="verde" />
      <Kpi icono="grafica" tono="morado" :valor="dinero(k.abonadomes, 0)" etiqueta="Abonado este mes" :chip="variacion" />
    </div>

    <div :class="tipo === 'institucion' ? '' : 'col-lateral'">
      <ServiciosTabla ref="tabla" compacto @cambio="cargar" />

      <section v-if="tipo !== 'institucion'" class="tarjeta">
        <div class="tarjeta-cab">
          <div>
            <h2>{{ tipo === 'guia' ? 'Experiencias que dirige' : 'Experiencias que promueve' }}</h2>
            <small>{{ tipo === 'guia' ? 'DIRIGE (1,1) · las que guía' : 'PROMUEVE (0,1) · las que origina este comercio' }}</small>
          </div>
          <RouterLink to="/c/experiencias/nueva" class="boton secundario icono" title="Nueva experiencia"><Icono nombre="mas" :tam="15" /></RouterLink>
        </div>
        <p v-if="!experiencias.length" class="vacio">Todavía no hay experiencias.</p>
        <article v-for="x in experiencias.slice(0, 5)" :key="x.titulo + x.fechaactivacion" class="exp">
          <MiniPaisaje class="exp-foto" :variante="x.titulo.length" />
          <div class="exp-txt">
            <strong>{{ x.titulo }}</strong>
            <small>{{ fecha(x.fechaactivacion) }} → {{ fecha(x.fechavencimiento) }} · cupo {{ x.cupomaximo }}</small>
            <div class="fila">
              <span class="chip punto" :class="TONO[x.estadovigencia]">{{ ETQ[x.estadovigencia] ?? x.estadovigencia }}</span>
              <span v-if="Number(x.porcentajedescuento) > 0" class="chip naranja">−{{ Number(x.porcentajedescuento) }} %</span>
            </div>
            <small>Dirige: {{ x.guia }}</small>
          </div>
          <Icono nombre="chevron-der" :tam="16" class="tenue" />
        </article>
        <RouterLink v-if="experiencias.length > 5" to="/c/experiencias" class="mini">Ver las {{ experiencias.length }} experiencias</RouterLink>
      </section>
    </div>
  </template>
  <p v-else class="cargando">Cargando panel…</p>
</template>

<style scoped>
.ficha { display: flex; align-items: center; gap: 16px; margin-bottom: 16px; }
.mini-foto { width: 64px; height: 50px; border-radius: 10px; flex-shrink: 0; }
.ficha-txt { min-width: 0; display: flex; flex-direction: column; gap: 4px; }
.ficha-nombre { font-size: 17px; }
.cap { text-transform: capitalize; }
.exp { display: flex; gap: 12px; align-items: center; padding: 10px; border: 1px solid var(--borde); border-radius: 10px; margin-bottom: 10px; }
.exp-foto { width: 58px; height: 58px; border-radius: 9px; flex-shrink: 0; }
.exp-txt { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 3px; }
.exp-txt strong { font-size: 13px; }
.exp-txt small { color: var(--tenue); font-size: 11.5px; }
</style>
