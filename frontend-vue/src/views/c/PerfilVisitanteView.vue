<script setup lang="ts">
// M-03 · Perfil del visitante y sus necesidades de accesibilidad · Autoría: Nadibeth Buiz
// REQ-C-02 (R y U del perfil; D condicionado). El documento es la clave del visitante: no se edita.
// La accesibilidad es multivaluada y opcional (tabla VISITANTE_ACCESIBILIDAD).
import { computed, onMounted, reactive, ref } from 'vue'
import { useRouter } from 'vue-router'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { avisar } from '@/stores/ui'
import { capital } from '@/lib/formato'
import Icono from '@/components/Icono.vue'
import Avatar from '@/components/Avatar.vue'

const router = useRouter()
const original = ref<Record<string, any> | null>(null)
const form = reactive({ nombres: '', apellidos: '', paisOrigen: '', idiomaNativo: '', telefonoEmergencia: '', grupoSanguineo: '', accesibilidad: [] as string[] })
const nueva = ref('')
const guardando = ref(false)
const catalogos = ref<{ paises: string[]; idiomas: string[]; gruposSanguineos: string[] }>({ paises: [], idiomas: [], gruposSanguineos: [] })

function rellenar(p: Record<string, any>) {
  original.value = p
  Object.assign(form, {
    nombres: p.nombres, apellidos: p.apellidos, paisOrigen: p.paisorigen, idiomaNativo: p.idiomanativo,
    telefonoEmergencia: p.telefonoemergencia, grupoSanguineo: p.gruposanguineo, accesibilidad: [...(p.accesibilidad ?? [])],
  })
}
onMounted(async () => {
  try {
    const [p, c] = await Promise.all([http.get(`/c/visitantes/${sesion.usuario!.idUsuario}/perfil`), http.get('/publico/catalogos')])
    rellenar(p.data)
    catalogos.value = c.data
  } catch (e) { avisar(mensajeError(e), 'error') }
})

const cambiado = computed(() => original.value && JSON.stringify(form) !== JSON.stringify({
  nombres: original.value.nombres, apellidos: original.value.apellidos, paisOrigen: original.value.paisorigen, idiomaNativo: original.value.idiomanativo,
  telefonoEmergencia: original.value.telefonoemergencia, grupoSanguineo: original.value.gruposanguineo, accesibilidad: original.value.accesibilidad ?? [] }))
const completo = computed(() => !!(form.nombres && form.apellidos && form.paisOrigen && form.idiomaNativo && form.telefonoEmergencia && form.grupoSanguineo))
const nombreCompleto = computed(() => `${form.nombres} ${form.apellidos}`.trim())
const act = computed(() => original.value?.actividad ?? {})
const tieneActividad = computed(() => ['credenciales', 'recorridos', 'visitas', 'evaluaciones'].some((k) => Number(act.value[k]) > 0))

const SUGERENCIAS: Record<string, string> = { 'movilidad reducida': 'Usa bastón; evitar escaleras largas', rampa: 'En museos y estaciones', 'baja visión': 'Información en letra grande', 'baja audición': 'Preferencia por información escrita' }
function iconoNecesidad(t: string) {
  const s = t.toLowerCase()
  if (/silla|movilidad|bast/.test(s)) return 'accesible'
  if (/rampa|ascensor|baño/.test(s)) return 'rampa'
  if (/visi|ciego/.test(s)) return 'vista'
  if (/audi|hipoac|sord/.test(s)) return 'oido'
  return 'info'
}
function agregar() {
  const t = nueva.value.trim()
  if (t && !form.accesibilidad.some((a) => a.toLowerCase() === t.toLowerCase())) form.accesibilidad.push(t)
  nueva.value = ''
}
function cancelar() { if (original.value) rellenar(original.value) }
async function guardar() {
  guardando.value = true
  try {
    const { data } = await http.put(`/c/visitantes/${sesion.usuario!.idUsuario}/perfil`, form)
    rellenar(data)
    sesion.renombrar(nombreCompleto.value)
    avisar('Perfil actualizado.')
  } catch (e) { avisar(mensajeError(e), 'error', 6500) } finally { guardando.value = false }
}
async function eliminar() {
  if (!confirm('¿Eliminar tu perfil y tu cuenta? Esta acción no se puede deshacer.')) return
  try {
    await http.delete(`/c/visitantes/${sesion.usuario!.idUsuario}`)
    sesion.cerrar()
    router.push('/login')
  } catch (e) { avisar(mensajeError(e), 'error', 6500) }
}
</script>

<template>
  <template v-if="original">
    <section class="tarjeta portada">
      <div class="banda" aria-hidden="true">
        <svg viewBox="0 0 800 120" preserveAspectRatio="none">
          <defs><linearGradient id="atardecer" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f6b25e" /><stop offset="1" stop-color="#f08a4b" /></linearGradient></defs>
          <rect width="800" height="120" fill="url(#atardecer)" />
          <circle cx="560" cy="64" r="22" fill="#ffe2a8" opacity=".9" />
          <path d="M0 120V80l60-26 50 18 70-34 60 26 80-30 70 28 60-18 80 30 70-22 70 20 70-12 60 10v50z" fill="#e57a3c" opacity=".8" />
          <path d="M0 120V96l80-14 90 12 100-18 90 16 110-14 100 14 90-10 140 14v24z" fill="#cf6a33" opacity=".85" />
        </svg>
      </div>
      <div class="identidad">
        <Avatar :nombre="nombreCompleto" :tam="64" color="#e8941f" class="avatar-grande" />
        <div class="id-txt">
          <h2>{{ nombreCompleto }}</h2>
          <div class="fila envolver">
            <span class="chip borde">{{ capital(original.tipodocumento) }} · {{ original.numerodocumento }}</span>
            <span class="chip azul">{{ form.paisOrigen }}</span>
            <span class="chip borde">{{ capital(form.idiomaNativo) }} · idioma nativo</span>
            <span class="chip punto" :class="completo ? 'verde' : 'naranja'">{{ completo ? 'Perfil completo' : 'Faltan datos' }}</span>
          </div>
        </div>
        <div class="fila derecha">
          <button class="boton secundario" :disabled="!cambiado" @click="cancelar">Cancelar</button>
          <button class="boton" :disabled="!cambiado || guardando" @click="guardar"><Icono nombre="check" :tam="15" />{{ guardando ? 'Guardando…' : 'Guardar cambios' }}</button>
        </div>
      </div>
    </section>

    <div class="col-lateral">
      <section class="tarjeta">
        <div class="tarjeta-cab"><div><h2>Datos personales</h2><small>El documento, el país de origen y el idioma nativo no se pueden modificar.</small></div></div>
        <div class="rejilla-3">
          <div class="campo"><label>Tipo de documento</label><div class="con-icono"><input :value="capital(original.tipodocumento)" disabled /><Icono nombre="candado" :tam="14" class="ico-der" /></div></div>
          <div class="campo"><label>Número de documento</label><div class="con-icono"><input :value="original.numerodocumento" disabled /><Icono nombre="candado" :tam="14" class="ico-der" /></div></div>
          <div class="campo"><label>País de origen</label>
            <div class="con-icono"><input :value="form.paisOrigen" disabled /><Icono nombre="candado" :tam="14" class="ico-der" /></div>
            <span class="ayuda">Es el país de origen, no el de residencia: no cambia.</span>
          </div>
          <div class="campo"><label>Nombres</label><input v-model="form.nombres" maxlength="60" /></div>
          <div class="campo"><label>Apellidos</label><input v-model="form.apellidos" maxlength="60" /></div>
          <div class="campo"><label>Idioma nativo</label>
            <div class="con-icono"><input :value="capital(form.idiomaNativo)" disabled /><Icono nombre="candado" :tam="14" class="ico-der" /></div>
            <span class="ayuda">No cambia. Ordena los guías por idioma (VA-C-02).</span>
          </div>
          <div class="campo"><label>Teléfono de emergencia</label><div class="con-icono"><Icono nombre="telefono" :tam="14" class="ico-izq" /><input v-model="form.telefonoEmergencia" maxlength="20" /></div></div>
          <div class="campo"><label>Grupo sanguíneo</label>
            <div class="con-icono"><Icono nombre="gota" :tam="14" class="ico-izq" />
              <select v-model="form.grupoSanguineo"><option v-for="g in catalogos.gruposSanguineos" :key="g">{{ g }}</option></select>
            </div>
            <span class="ayuda">Sistema ABO/Rh (RD-22).</span>
          </div>
        </div>
      </section>

      <section class="tarjeta">
        <div class="tarjeta-cab"><div><h2>Necesidades de accesibilidad</h2><small>Multivaluado y opcional; sugiere rutas y paradas accesibles.</small></div></div>
        <div class="pila">
          <div v-for="(a, i) in form.accesibilidad" :key="a" class="necesidad">
            <span class="nec-ico"><Icono :nombre="iconoNecesidad(a)" :tam="16" /></span>
            <div class="nec-txt"><strong>{{ a }}</strong><small v-if="SUGERENCIAS[a.toLowerCase()]">{{ SUGERENCIAS[a.toLowerCase()] }}</small></div>
            <button class="boton texto icono" :aria-label="'Quitar ' + a" @click="form.accesibilidad.splice(i, 1)"><Icono nombre="x" :tam="14" /></button>
          </div>
          <p v-if="!form.accesibilidad.length" class="vacio">No has declarado necesidades de accesibilidad.</p>
          <form class="fila" @submit.prevent="agregar">
            <input v-model="nueva" class="entrada" placeholder="Agregar otra especificación" maxlength="100" />
            <button class="boton secundario icono" aria-label="Agregar"><Icono nombre="mas" :tam="15" /></button>
          </form>
        </div>
      </section>
    </div>

    <section class="tarjeta actividad">
      <strong>Actividad</strong>
      <div class="act"><span class="ai azul"><Icono nombre="credencial" :tam="15" /></span><b>{{ act.credenciales }}</b><small>Credenciales</small></div>
      <div class="act"><span class="ai verde"><Icono nombre="recorrido" :tam="15" /></span><b>{{ act.recorridos }}</b><small>Recorridos</small></div>
      <div class="act"><span class="ai naranja"><Icono nombre="visita" :tam="15" /></span><b>{{ act.visitas }}</b><small>Visitas</small></div>
      <div class="act"><span class="ai morado"><Icono nombre="estrella" :tam="15" /></span><b>{{ act.evaluaciones }}</b><small>Evaluaciones</small></div>
      <p v-if="tieneActividad" class="aviso alerta peq derecha bloqueo">
        <Icono nombre="candado" :tam="15" /><span><b>No se puede eliminar el perfil</b> mientras tenga credenciales, recorridos, visitas, evaluaciones o incidencias (REQ-C-02).</span>
      </p>
      <button class="boton peligro" :class="{ derecha: !tieneActividad }" :disabled="tieneActividad" @click="eliminar"><Icono nombre="borrar" :tam="14" />Eliminar perfil</button>
    </section>
  </template>
  <p v-else class="cargando">Cargando perfil…</p>
</template>

<style scoped>
.portada { padding: 0; overflow: hidden; margin-bottom: 16px; }
.banda { height: 96px; }
.banda svg { width: 100%; height: 100%; display: block; }
.identidad { display: flex; align-items: flex-end; gap: 16px; padding: 0 20px 16px; margin-top: -30px; flex-wrap: wrap; }
.avatar-grande { border: 4px solid #fff; box-shadow: var(--sombra); }
.id-txt { display: flex; flex-direction: column; gap: 6px; padding-bottom: 2px; }
.id-txt h2 { font-size: 18px; }
.rejilla-3 { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 14px; }
@media (max-width: 900px) { .rejilla-3 { grid-template-columns: 1fr 1fr; } }
.necesidad { display: flex; align-items: center; gap: 10px; padding: 10px; border: 1px solid var(--borde); border-radius: 10px; background: #fafbfe; }
.nec-ico { width: 32px; height: 32px; border-radius: 8px; background: var(--primario-suave); color: var(--primario); display: grid; place-items: center; }
.nec-txt { flex: 1; display: flex; flex-direction: column; }
.nec-txt small { color: var(--tenue); font-size: 11.5px; }
.actividad { margin-top: 16px; display: flex; align-items: center; gap: 18px; flex-wrap: wrap; }
.act { display: flex; align-items: center; gap: 8px; }
.act b { font-size: 17px; }
.act small { color: var(--tenue); font-size: 11.5px; }
.ai { width: 30px; height: 30px; border-radius: 8px; display: grid; place-items: center; }
.ai.azul { background: var(--primario-suave); color: var(--primario); }
.ai.verde { background: var(--verde-suave); color: var(--verde); }
.ai.naranja { background: var(--naranja-suave); color: var(--naranja); }
.ai.morado { background: var(--morado-suave); color: var(--morado); }
.bloqueo { max-width: 380px; }
</style>
