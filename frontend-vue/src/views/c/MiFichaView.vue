<script setup lang="ts">
// Ficha propia del comercio, guía, institución o funcionario + cambio de contraseña · Autoría: Nadibeth Buiz
// REQ-C-03 U (guía), REQ-C-04 U (comercio), REQ-C-05 U (institución), REQ-C-09 U (funcionario), REQ-C-01 U (clave).
// Los identificadores (RIF, RTN + licencia, cédula) son la clave del actor y no se editan.
import { computed, onMounted, reactive, ref } from 'vue'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { avisar } from '@/stores/ui'
import { capital } from '@/lib/formato'
import Icono from '@/components/Icono.vue'
import Avatar from '@/components/Avatar.vue'

const tipo = computed(() => sesion.usuario!.tipoActor)
const TITULOS: Record<string, string> = { comercio: 'Perfil del comercio', guia: 'Mi ficha de guía', institucion: 'Perfil institucional', funcionario: 'Mi perfil' }

const f = reactive<Record<string, any>>({})
const cat = ref<Record<string, any>>({ territorio: {}, idiomas: [], especialidades: [], categorias: [], niveles: [], acreditaciones: [] })
const listo = ref(false)
const guardando = ref(false)
const nuevoIdioma = ref('')
const nuevaEsp = ref('')

onMounted(async () => {
  try {
    cat.value = (await http.get('/publico/catalogos')).data
    const id = sesion.usuario!.idUsuario
    if (tipo.value === 'funcionario') {
      Object.assign(f, (await http.get(`/c/funcionarios/${sesion.usuario!.identificador}/ficha`)).data)
    } else {
      const p = (await http.get(`/c/oferentes/${id}/panel`)).data.ficha
      Object.assign(f, p)
      if (tipo.value === 'guia') {
        const g = (await http.get(`/c/guias/${encodeURIComponent(p.numerortn)}/${encodeURIComponent(p.codigolicencia)}/ficha`)).data
        f.idiomas = g.idiomas; f.especialidades = g.especialidades
      }
      if (tipo.value === 'comercio') f.cuenta = ''
    }
    listo.value = true
  } catch (e) { avisar(mensajeError(e), 'error') }
})

const nombre = computed(() => tipo.value === 'comercio' ? f.razonsocial : tipo.value === 'institucion' ? f.denominacionoficial : `${f.nombres ?? ''} ${f.apellidos ?? ''}`)
const municipios = computed<string[]>(() => cat.value.territorio?.[f.estadozona] ?? [])

async function guardar() {
  guardando.value = true
  try {
    let r
    if (tipo.value === 'comercio') r = await http.put(`/c/comercios/${f.rifcomercio}`, { razonSocial: f.razonsocial, categoria: f.categoriacomercial, aforo: f.aforo, permiso: f.numeropermisosanitario, cuenta: f.cuenta, horaApertura: f.horaapertura, horaCierre: f.horacierre })
    else if (tipo.value === 'guia') r = await http.put(`/c/guias/${encodeURIComponent(f.numerortn)}/${encodeURIComponent(f.codigolicencia)}`, { nombres: f.nombres, apellidos: f.apellidos, acreditacion: f.acreditacion, aniosTrayectoria: f.aniostrayectoria, tarifaHoraria: f.tarifahoraria, estadoZona: f.estadozona, municipioZona: f.municipiozona, idiomas: f.idiomas, especialidades: f.especialidades })
    else if (tipo.value === 'institucion') r = await http.put(`/c/instituciones/${f.rifinstitucion}`, { denominacion: f.denominacionoficial, nivel: f.nivelterritorial, decreto: f.decretoadscripcion })
    else r = await http.put(`/c/funcionarios/${encodeURIComponent(f.cedulafuncionario)}`, { nombres: f.nombres, apellidos: f.apellidos, cargo: f.cargo, correo: f.correoinstitucional })
    avisar(r.data.mensaje)
    sesion.renombrar(nombre.value.trim())
    if (tipo.value === 'comercio') f.cuenta = ''
  } catch (e) { avisar(mensajeError(e), 'error', 7000) } finally { guardando.value = false }
}
function agregar(lista: 'idiomas' | 'especialidades', valor: { value: string }) {
  const v = valor.value.trim()
  if (v && !f[lista].includes(v)) f[lista].push(v)
  valor.value = ''
}

const clave = reactive({ actual: '', nueva: '', repetir: '' })
async function cambiarClave() {
  if (clave.nueva !== clave.repetir) { avisar('La contraseña nueva no coincide al repetirla.', 'error'); return }
  try {
    const { data } = await http.post(`/c/usuarios/${sesion.usuario!.idUsuario}/clave`, { actual: clave.actual, nueva: clave.nueva })
    avisar(data.mensaje)
    Object.assign(clave, { actual: '', nueva: '', repetir: '' })
  } catch (e) { avisar(mensajeError(e), 'error', 6500) }
}
</script>

<template>
  <template v-if="listo">
    <section class="tarjeta cab">
      <Avatar :nombre="nombre" :tam="54" />
      <div>
        <h2>{{ nombre }}</h2>
        <div class="fila envolver">
          <span class="chip azul">{{ TITULOS[tipo] }}</span>
          <span class="chip borde mono">{{ sesion.usuario?.identificador }}</span>
          <span v-if="tipo === 'funcionario'" class="chip borde">{{ f.denominacionoficial }}</span>
          <span v-if="f.esenlace" class="chip oro">Enlace de su institución</span>
        </div>
      </div>
      <button class="boton derecha" :disabled="guardando" @click="guardar"><Icono nombre="check" :tam="15" />{{ guardando ? 'Guardando…' : 'Guardar cambios' }}</button>
    </section>

    <div class="col-lateral">
      <section class="tarjeta">
        <div class="tarjeta-cab"><div><h2>Datos de la ficha</h2><small>El identificador es la clave del actor y no se modifica.</small></div></div>

        <div v-if="tipo === 'comercio'" class="rejilla-2">
          <div class="campo"><label>RIF</label><input :value="f.rifcomercio" disabled /></div>
          <div class="campo"><label>Razón social</label><input v-model="f.razonsocial" /></div>
          <div class="campo"><label>Categoría comercial</label><select v-model="f.categoriacomercial"><option v-for="c in cat.categorias" :key="c" :value="c">{{ capital(c) }}</option></select></div>
          <div class="campo"><label>Aforo</label><input v-model.number="f.aforo" type="number" min="1" /><span class="ayuda">Mayor que 0 (RD-10).</span></div>
          <div class="campo"><label>Permiso sanitario</label><input v-model="f.numeropermisosanitario" /></div>
          <div class="campo"><label>Cuenta bancaria</label><input v-model="f.cuenta" maxlength="20" :placeholder="`•••• •••• •••• ${f.cuentaultimos4}`" inputmode="numeric" /><span class="ayuda">20 dígitos. Déjala vacía para conservar la actual.</span></div>
          <div class="campo"><label>Abre</label><input v-model="f.horaapertura" type="time" /></div>
          <div class="campo"><label>Cierra</label><input v-model="f.horacierre" type="time" /><span class="ayuda">Debe ser posterior a la apertura (RR-C-12).</span></div>
        </div>

        <div v-else-if="tipo === 'guia'" class="pila">
          <div class="rejilla-2">
            <div class="campo"><label>Número RTN</label><input :value="f.numerortn" disabled /></div>
            <div class="campo"><label>Código de licencia</label><input :value="f.codigolicencia" disabled /></div>
            <div class="campo"><label>Nombres</label><input v-model="f.nombres" /></div>
            <div class="campo"><label>Apellidos</label><input v-model="f.apellidos" /></div>
            <div class="campo"><label>Acreditación oficial</label><input v-model="f.acreditacion" list="acreds" /><datalist id="acreds"><option v-for="a in cat.acreditaciones" :key="a" :value="a" /></datalist></div>
            <div class="campo"><label>Años de trayectoria</label><input v-model.number="f.aniostrayectoria" type="number" min="0" /></div>
            <div class="campo"><label>Tarifa horaria (USD)</label><input v-model.number="f.tarifahoraria" type="number" min="0.01" step="0.01" /><span class="ayuda">Mayor que 0 (RD-10).</span></div>
            <div class="campo"><label>Estado de la zona</label><select v-model="f.estadozona"><option v-for="(_, e) in cat.territorio" :key="e" :value="e">{{ e }}</option></select></div>
            <div class="campo"><label>Municipio asignado</label><select v-model="f.municipiozona"><option v-for="m in municipios" :key="m">{{ m }}</option></select></div>
          </div>
          <div class="campo"><label>Idiomas</label>
            <div class="chips-entrada"><span v-for="(i, k) in f.idiomas" :key="i" class="chip">{{ capital(i) }}<button class="chip-quitar" @click="f.idiomas.splice(k, 1)"><Icono nombre="x" :tam="11" /></button></span>
              <input :value="nuevoIdioma" list="idiomas-l" placeholder="+ Agregar" @change="agregar('idiomas', $event.target as HTMLInputElement)" /><datalist id="idiomas-l"><option v-for="i in cat.idiomas" :key="i" :value="i" /></datalist></div>
          </div>
          <div class="campo"><label>Especialidades</label>
            <div class="chips-entrada"><span v-for="(e, k) in f.especialidades" :key="e" class="chip">{{ e }}<button class="chip-quitar" @click="f.especialidades.splice(k, 1)"><Icono nombre="x" :tam="11" /></button></span>
              <input :value="nuevaEsp" list="esp-l" placeholder="+ Agregar" @change="agregar('especialidades', $event.target as HTMLInputElement)" /><datalist id="esp-l"><option v-for="e in cat.especialidades" :key="e" :value="e" /></datalist></div>
            <span class="ayuda">Al menos un idioma y una especialidad (RR-C-11).</span>
          </div>
        </div>

        <div v-else-if="tipo === 'institucion'" class="rejilla-2">
          <div class="campo"><label>RIF</label><input :value="f.rifinstitucion" disabled /></div>
          <div class="campo"><label>Denominación oficial</label><input v-model="f.denominacionoficial" /></div>
          <div class="campo"><label>Nivel territorial</label><select v-model="f.nivelterritorial"><option v-for="n in cat.niveles" :key="n" :value="n">{{ capital(n) }}</option></select></div>
          <div class="campo"><label>Decreto de adscripción</label><input v-model="f.decretoadscripcion" /></div>
          <div class="campo"><label>Enlace</label><input :value="f.enlace" disabled /><span class="ayuda">Se cambia en «Funcionarios» (RE-31).</span></div>
        </div>

        <div v-else class="rejilla-2">
          <div class="campo"><label>Cédula</label><input :value="f.cedulafuncionario" disabled /></div>
          <div class="campo"><label>Institución</label><input :value="f.denominacionoficial" disabled /></div>
          <div class="campo"><label>Nombres</label><input v-model="f.nombres" /></div>
          <div class="campo"><label>Apellidos</label><input v-model="f.apellidos" /></div>
          <div class="campo"><label>Cargo</label><input v-model="f.cargo" /></div>
          <div class="campo"><label>Correo institucional</label><input v-model="f.correoinstitucional" type="email" /></div>
        </div>
      </section>

      <section class="tarjeta">
        <div class="tarjeta-cab"><div><h2>Cambiar contraseña</h2><small>Se verifica la actual con bcrypt dentro de la base (fn_cambiar_clave).</small></div></div>
        <form class="pila" @submit.prevent="cambiarClave">
          <div class="campo"><label>Contraseña actual</label><input v-model="clave.actual" type="password" required autocomplete="current-password" /></div>
          <div class="campo"><label>Contraseña nueva</label><input v-model="clave.nueva" type="password" minlength="8" required autocomplete="new-password" /><span class="ayuda">Mínimo 8 caracteres.</span></div>
          <div class="campo"><label>Repite la nueva</label><input v-model="clave.repetir" type="password" minlength="8" required autocomplete="new-password" /></div>
          <button class="boton secundario"><Icono nombre="candado" :tam="14" />Actualizar contraseña</button>
        </form>
      </section>
    </div>
  </template>
  <p v-else class="cargando">Cargando ficha…</p>
</template>

<style scoped>
.cab { display: flex; align-items: center; gap: 14px; margin-bottom: 16px; flex-wrap: wrap; }
.cab h2 { font-size: 17px; margin-bottom: 5px; }
.rejilla-2 { display: grid; grid-template-columns: 1fr 1fr; gap: 14px; }
.chips-entrada { display: flex; flex-wrap: wrap; gap: 6px; align-items: center; border: 1px solid var(--borde-fuerte); border-radius: 8px; padding: 6px 8px; }
.chips-entrada input { border: 0 !important; box-shadow: none !important; padding: 3px 4px !important; width: 140px !important; font-size: 12.5px; color: var(--primario); }
</style>
