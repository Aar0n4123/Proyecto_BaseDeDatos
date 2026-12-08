<script setup lang="ts">
// M-02 · Registro de actor (formulario según el tipo) · Autoría: Nadibeth Buiz
// REQ-C-01 a REQ-C-05: crea la cuenta (contraseña con bcrypt) y su actor en una sola transacción.
// Cada actor tiene exactamente una cuenta (RR-C-01). El funcionario no se registra solo: lo da de
// alta su institución (REQ-C-09). La institución se registra junto con su funcionario enlace (RE-31).
import { computed, onMounted, reactive, ref } from 'vue'
import { RouterLink, useRouter } from 'vue-router'
import { http, mensajeError } from '@/api/http'
import { sesion } from '@/stores/sesion'
import { capital } from '@/lib/formato'
import Icono from '@/components/Icono.vue'

type Tipo = 'visitante' | 'guia' | 'comercio' | 'institucion'
const router = useRouter()
const paso = ref(1)
const tipo = ref<Tipo>('guia')
const error = ref('')
const enviando = ref(false)
const cat = ref<Record<string, any>>({ territorio: {}, idiomas: [], especialidades: [], acreditaciones: [], categorias: [], paises: [], niveles: [], gruposSanguineos: [] })
onMounted(async () => { try { cat.value = (await http.get('/publico/catalogos')).data } catch { /* el formulario funciona sin sugerencias */ } })

const TIPOS = [
  { valor: 'visitante', titulo: 'Visitante', sub: 'Recorre y reserva', icono: 'perfil' },
  { valor: 'guia', titulo: 'Guía', sub: 'Ofrece y dirige', icono: 'explorar' },
  { valor: 'comercio', titulo: 'Comercio', sub: 'Ofrece y promueve', icono: 'tienda' },
  { valor: 'institucion', titulo: 'Institución', sub: 'Gestiona y regula', icono: 'institucion' },
] as const
const TITULO: Record<Tipo, string> = { visitante: 'Registro de visitante', guia: 'Registro de guía turístico', comercio: 'Registro de comercio', institucion: 'Registro de institución' }
const RESUMEN: Record<Tipo, string> = { visitante: 'Documento, país e idioma', guia: 'RTN, licencia, idiomas y zona', comercio: 'RIF, categoría y horario', institucion: 'RIF, nivel y enlace' }

const v = reactive({ tipoDocumento: 'cédula', numeroDocumento: '', nombres: '', apellidos: '', paisOrigen: 'Venezuela', idiomaNativo: 'español', telefonoEmergencia: '', grupoSanguineo: 'O+', accesibilidad: [] as string[] })
const g = reactive({ numeroRTN: 'RTN-', codigoLicencia: 'LIC-', acreditacion: '', nombres: '', apellidos: '', aniosTrayectoria: 1, tarifaHoraria: 20, estadoZona: 'Mérida', municipioZona: 'Libertador', idiomas: ['español'] as string[], especialidades: [] as string[] })
const c = reactive({ rif: 'J-', razonSocial: '', categoria: '', aforo: 20, permiso: '', cuenta: '', horaApertura: '08:00', horaCierre: '18:00' })
const i = reactive({ rif: 'G-', denominacion: '', nivel: 'municipal', decreto: '', cedulaEnlace: 'V-', nombresEnlace: '', apellidosEnlace: '', cargoEnlace: '', correoEnlace: '' })
const cuenta = reactive({ clave: '', repetir: '', claveEnlace: '' })
const verClave = ref(false)
const extra = reactive({ idioma: '', especialidad: '', necesidad: '' })

const municipios = computed<string[]>(() => cat.value.territorio?.[g.estadoZona] ?? [])
function agregar(lista: string[], campo: 'idioma' | 'especialidad' | 'necesidad') {
  const x = extra[campo].trim()
  if (x && !lista.includes(x)) lista.push(x)
  extra[campo] = ''
}

function continuar() {
  error.value = ''
  if (paso.value === 2 && tipo.value === 'guia' && (!g.idiomas.length || !g.especialidades.length)) {
    error.value = 'RR-C-11: agrega al menos un idioma y una especialidad.'
    return
  }
  paso.value++
}
/** Acepta la cédula con o sin «V-» o puntos (27.845.613, V27845613) y la deja como V-27845613. */
function normalizarCedula(valor: string) {
  const s = valor.trim().toUpperCase().replace(/\./g, '')
  return /^\d{6,9}$/.test(s) ? 'V-' + s : s.replace(/^([VE])(\d)/, '$1-$2')
}
async function registrar() {
  error.value = ''
  if (cuenta.clave.length < 8) { error.value = 'La contraseña debe tener al menos 8 caracteres.'; return }
  if (cuenta.clave !== cuenta.repetir) { error.value = 'Las contraseñas no coinciden.'; return }
  if (tipo.value === 'institucion' && cuenta.claveEnlace.length < 8) { error.value = 'La contraseña del enlace debe tener al menos 8 caracteres.'; return }
  enviando.value = true
  try {
    // La cédula se guarda siempre como «V-12345678», igual que la escribe el login.
    const numero = v.tipoDocumento === 'cédula' ? normalizarCedula(v.numeroDocumento) : v.numeroDocumento.trim().toUpperCase()
    const cuerpo = tipo.value === 'visitante' ? { ...v, numeroDocumento: numero, clave: cuenta.clave }
      : tipo.value === 'guia' ? { ...g, clave: cuenta.clave }
      : tipo.value === 'comercio' ? { ...c, clave: cuenta.clave }
      : { ...i, clave: cuenta.clave, claveEnlace: cuenta.claveEnlace }
    const { data } = await http.post(`/publico/registro/${tipo.value}`, cuerpo)
    sesion.iniciar(data)
    router.push('/')
  } catch (e) { error.value = mensajeError(e) } finally { enviando.value = false }
}
</script>

<template>
  <div class="registro">
    <section class="escena">
      <svg class="fondo" viewBox="0 0 600 820" preserveAspectRatio="xMidYMax slice" aria-hidden="true">
        <defs>
          <linearGradient id="noche" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#141c56" /><stop offset=".6" stop-color="#26306e" /><stop offset="1" stop-color="#3c3f7d" /></linearGradient>
          <linearGradient id="nieve" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff" /><stop offset="1" stop-color="#c9d2f0" /></linearGradient>
        </defs>
        <rect width="600" height="820" fill="url(#noche)" />
        <g fill="#fff" opacity=".6"><circle cx="80" cy="90" r="1" /><circle cx="210" cy="60" r=".8" /><circle cx="520" cy="120" r="1" /><circle cx="300" cy="200" r=".7" /><circle cx="560" cy="300" r=".8" /></g>
        <g fill="#fff"><circle v-for="(p, k) in [[350,300],[366,282],[388,270],[412,266],[436,270],[458,282],[474,300],[484,320]]" :key="k" :cx="p[0]" :cy="p[1]" r="2" /></g>
        <circle cx="420" cy="470" r="44" fill="#f7e6b5" opacity=".95" />
        <path d="M120 820 L300 560 L340 600 L420 520 L600 720 V820Z" fill="#33366f" />
        <path d="M300 560 L330 600 L318 606 L300 590 L284 612 L270 600Z M420 520 L452 556 L436 560 L420 548 L404 566 L394 556Z" fill="url(#nieve)" />
        <path d="M0 820 V700 L120 610 L210 680 L300 640 L420 720 L600 660 V820Z" fill="#232657" />
        <path d="M0 820 V760 L140 720 L280 760 L420 730 L600 770 V820Z" fill="#171a44" />
      </svg>
      <div class="esc-txt">
        <div class="logo"><span class="logo-ico"><Icono nombre="ubicacion" :tam="16" :grosor="2.2" /></span>Rutas<b>Venezuela</b></div>
        <div class="lema">
          <p class="antet">Únete a la red</p>
          <h1>Tu Venezuela,<br />contada por su gente.</h1>
          <p class="bajada">Visitantes, guías, comercios e instituciones comparten una misma plataforma con datos verificados.</p>
        </div>
        <ol class="pasos">
          <li :class="{ hecho: paso > 1, actual: paso === 1 }"><span>{{ paso > 1 ? '✓' : 1 }}</span><div><b>Tipo de actor</b><small>{{ TIPOS.find((t) => t.valor === tipo)?.titulo }}</small></div></li>
          <li :class="{ hecho: paso > 2, actual: paso === 2 }"><span>{{ paso > 2 ? '✓' : 2 }}</span><div><b>Datos del actor</b><small>{{ RESUMEN[tipo] }}</small></div></li>
          <li :class="{ actual: paso === 3 }"><span>3</span><div><b>Cuenta y contraseña</b><small>Se cifra al guardar</small></div></li>
        </ol>
      </div>
    </section>

    <section class="panel">
      <div class="tricolor" aria-hidden="true"><i /><i /><i /></div>
      <div class="caja">
        <div class="fila entre"><span class="chip azul">Paso {{ paso }} de 3</span><span class="peq tenue">¿Ya tienes cuenta? <RouterLink to="/login" class="fuerte">Inicia sesión</RouterLink></span></div>
        <h2>{{ TITULO[tipo] }}</h2>
        <p class="tenue peq">El tipo de actor define el formulario; cada actor queda con exactamente una cuenta (RR-C-01).</p>

        <p class="etq">Tipo de actor</p>
        <div class="tipos">
          <button v-for="t in TIPOS" :key="t.valor" type="button" class="tipo" :class="{ activo: tipo === t.valor }" :disabled="paso === 3" @click="tipo = t.valor">
            <Icono :nombre="t.icono" :tam="17" /><b>{{ t.titulo }}</b><small>{{ t.sub }}</small>
          </button>
          <button type="button" class="tipo" disabled title="REQ-C-09"><Icono nombre="documento" :tam="17" /><b>Funcionario</b><small>Lo registra su institución</small></button>
        </div>

        <form class="pila" @submit.prevent="paso < 3 ? continuar() : registrar()">
          <!-- ---------- Paso 2 ---------- -->
          <template v-if="paso === 2">
            <div v-if="tipo === 'visitante'" class="rejilla-3">
              <div class="campo"><label>Tipo de documento <span class="req">*</span></label><select v-model="v.tipoDocumento"><option value="cédula">Cédula</option><option value="pasaporte">Pasaporte</option></select></div>
              <div class="campo"><label>Número de documento <span class="req">*</span></label><input v-model="v.numeroDocumento" required :placeholder="v.tipoDocumento === 'cédula' ? 'V-27845613' : '567812345'" /></div>
              <div class="campo"><label>País de origen <span class="req">*</span></label><input v-model="v.paisOrigen" list="paises" required /><datalist id="paises"><option v-for="p in cat.paises" :key="p" :value="p" /></datalist></div>
              <div class="campo"><label>Nombres <span class="req">*</span></label><input v-model="v.nombres" required /></div>
              <div class="campo"><label>Apellidos <span class="req">*</span></label><input v-model="v.apellidos" required /></div>
              <div class="campo"><label>Idioma nativo <span class="req">*</span></label><select v-model="v.idiomaNativo"><option v-for="x in cat.idiomas" :key="x" :value="x">{{ capital(x) }}</option></select></div>
              <div class="campo"><label>Teléfono de emergencia <span class="req">*</span></label><input v-model="v.telefonoEmergencia" required placeholder="+58 414 555 0198" /></div>
              <div class="campo"><label>Grupo sanguíneo <span class="req">*</span></label><select v-model="v.grupoSanguineo"><option v-for="x in cat.gruposSanguineos" :key="x">{{ x }}</option></select></div>
              <div class="campo ancho3"><label>Necesidades de accesibilidad (opcional)</label>
                <div class="chips-entrada"><span v-for="(n, k) in v.accesibilidad" :key="n" class="chip">{{ n }}<button type="button" class="chip-quitar" @click="v.accesibilidad.splice(k, 1)"><Icono nombre="x" :tam="11" /></button></span>
                  <input v-model="extra.necesidad" placeholder="+ Agregar (Enter)" @keydown.enter.prevent="agregar(v.accesibilidad, 'necesidad')" /></div>
              </div>
            </div>

            <div v-else-if="tipo === 'guia'" class="rejilla-3">
              <div class="campo"><label>Número RTN <span class="req">*</span></label><input v-model="g.numeroRTN" required /><span class="ayuda">Registro Turístico Nacional.</span></div>
              <div class="campo"><label>Código de licencia <span class="req">*</span></label><input v-model="g.codigoLicencia" required /><span class="ayuda">RTN + código = identificador del guía.</span></div>
              <div class="campo"><label>Acreditación oficial <span class="req">*</span></label><input v-model="g.acreditacion" list="acreds" required placeholder="Guía certificado · Nivel II" /><datalist id="acreds"><option v-for="a in cat.acreditaciones" :key="a" :value="a" /></datalist></div>
              <div class="campo"><label>Nombres <span class="req">*</span></label><input v-model="g.nombres" required /></div>
              <div class="campo"><label>Apellidos <span class="req">*</span></label><input v-model="g.apellidos" required /></div>
              <div class="campo"><label>Años de trayectoria</label><input v-model.number="g.aniosTrayectoria" type="number" min="0" /></div>
              <div class="campo"><label>Tarifa horaria (USD) <span class="req">*</span></label><input v-model.number="g.tarifaHoraria" type="number" min="0.01" step="0.01" required /><span class="ayuda">Mayor que 0 (RD-10).</span></div>
              <div class="campo"><label>Estado</label><select v-model="g.estadoZona" @change="g.municipioZona = municipios[0] ?? ''"><option v-for="(_, e) in cat.territorio" :key="e" :value="e">{{ e }}</option></select></div>
              <div class="campo"><label>Municipio asignado <span class="req">*</span></label><select v-model="g.municipioZona"><option v-for="m in municipios" :key="m">{{ m }}</option></select><span class="ayuda">Zona donde trabaja (ASIGNADO_A).</span></div>
              <div class="campo ancho3"><label>Idiomas <span class="req">*</span></label>
                <div class="chips-entrada"><span v-for="(x, k) in g.idiomas" :key="x" class="chip">{{ capital(x) }}<button type="button" class="chip-quitar" @click="g.idiomas.splice(k, 1)"><Icono nombre="x" :tam="11" /></button></span>
                  <input v-model="extra.idioma" list="idiomas" placeholder="+ Agregar" @change="agregar(g.idiomas, 'idioma')" @keydown.enter.prevent="agregar(g.idiomas, 'idioma')" /><datalist id="idiomas"><option v-for="x in cat.idiomas" :key="x" :value="x" /></datalist></div>
              </div>
              <div class="campo ancho3"><label>Especialidades <span class="req">*</span></label>
                <div class="chips-entrada"><span v-for="(x, k) in g.especialidades" :key="x" class="chip">{{ x }}<button type="button" class="chip-quitar" @click="g.especialidades.splice(k, 1)"><Icono nombre="x" :tam="11" /></button></span>
                  <input v-model="extra.especialidad" list="esps" placeholder="+ Agregar" @change="agregar(g.especialidades, 'especialidad')" @keydown.enter.prevent="agregar(g.especialidades, 'especialidad')" /><datalist id="esps"><option v-for="x in cat.especialidades" :key="x" :value="x" /></datalist></div>
                <span class="ayuda">Al menos un idioma y una especialidad (RR-C-11).</span>
              </div>
            </div>

            <div v-else-if="tipo === 'comercio'" class="rejilla-3">
              <div class="campo"><label>RIF <span class="req">*</span></label><input v-model="c.rif" required pattern="[Jj]-[0-9]{8}-[0-9]" placeholder="J-40123456-7" /><span class="ayuda">J-########-#</span></div>
              <div class="campo"><label>Razón social <span class="req">*</span></label><input v-model="c.razonSocial" required /></div>
              <div class="campo"><label>Categoría <span class="req">*</span></label><select v-model="c.categoria" required><option value="" disabled>Elige una categoría</option><option v-for="x in cat.categorias" :key="x" :value="x">{{ x }}</option></select></div>
              <div class="campo"><label>Aforo <span class="req">*</span></label><input v-model.number="c.aforo" type="number" min="1" required /></div>
              <div class="campo"><label>Permiso sanitario <span class="req">*</span></label><input v-model="c.permiso" required placeholder="PS-MER-2025-0187" /></div>
              <div class="campo"><label>Cuenta bancaria <span class="req">*</span></label><input v-model="c.cuenta" required pattern="[0-9]{20}" inputmode="numeric" maxlength="20" placeholder="20 dígitos" /></div>
              <div class="campo"><label>Abre <span class="req">*</span></label><input v-model="c.horaApertura" type="time" required /></div>
              <div class="campo"><label>Cierra <span class="req">*</span></label><input v-model="c.horaCierre" type="time" required /><span class="ayuda">Posterior a la apertura (RR-C-12).</span></div>
            </div>

            <div v-else class="pila">
              <div class="rejilla-3">
                <div class="campo"><label>RIF <span class="req">*</span></label><input v-model="i.rif" required pattern="[GJgj]-[0-9]{8}-[0-9]" placeholder="G-20003456-1" /></div>
                <div class="campo ancho2"><label>Denominación oficial <span class="req">*</span></label><input v-model="i.denominacion" required /></div>
                <div class="campo"><label>Nivel territorial <span class="req">*</span></label><select v-model="i.nivel"><option v-for="n in cat.niveles" :key="n" :value="n">{{ capital(n) }}</option></select></div>
                <div class="campo ancho2"><label>Decreto de adscripción <span class="req">*</span></label><input v-model="i.decreto" required /></div>
              </div>
              <p class="etq">Funcionario enlace (TIENE_ENLACE, RE-31)</p>
              <div class="rejilla-3">
                <div class="campo"><label>Cédula <span class="req">*</span></label><input v-model="i.cedulaEnlace" required pattern="[VEve]-[0-9]{6,9}" /></div>
                <div class="campo"><label>Nombres <span class="req">*</span></label><input v-model="i.nombresEnlace" required /></div>
                <div class="campo"><label>Apellidos <span class="req">*</span></label><input v-model="i.apellidosEnlace" required /></div>
                <div class="campo"><label>Cargo <span class="req">*</span></label><input v-model="i.cargoEnlace" required /></div>
                <div class="campo ancho2"><label>Correo institucional <span class="req">*</span></label><input v-model="i.correoEnlace" type="email" required /></div>
              </div>
            </div>
          </template>

          <!-- ---------- Paso 3 ---------- -->
          <template v-if="paso === 3">
            <div class="rejilla-3">
              <div class="campo"><label>Contraseña <span class="req">*</span></label>
                <div class="con-icono"><input v-model="cuenta.clave" :type="verClave ? 'text' : 'password'" minlength="8" required autocomplete="new-password" />
                  <button type="button" class="ico-der ojo" @click="verClave = !verClave"><Icono :nombre="verClave ? 'ojo-no' : 'ojo'" :tam="16" /></button></div>
                <span class="ayuda">Mínimo 8 caracteres.</span></div>
              <div class="campo"><label>Repite la contraseña <span class="req">*</span></label><input v-model="cuenta.repetir" :type="verClave ? 'text' : 'password'" minlength="8" required autocomplete="new-password" /></div>
              <div v-if="tipo === 'institucion'" class="campo"><label>Contraseña del enlace <span class="req">*</span></label><input v-model="cuenta.claveEnlace" type="password" minlength="8" required /><span class="ayuda">Su propia cuenta de funcionario.</span></div>
            </div>
            <p class="aviso info peq"><Icono nombre="candado" :tam="15" /><span>La contraseña se guarda cifrada con <b>bcrypt</b> dentro de la base (fn_crear_usuario); nadie, ni el sistema, puede leerla.</span></p>
          </template>

          <p v-if="error" class="aviso error" role="alert"><Icono nombre="incidencia" :tam="15" /><span>{{ error }}</span></p>

          <div class="fila entre pie">
            <button type="button" class="boton secundario" :disabled="paso === 1" @click="paso--; error = ''"><Icono nombre="flecha-izq" :tam="15" />Atrás</button>
            <button class="boton" :disabled="enviando">{{ paso < 3 ? 'Continuar' : enviando ? 'Creando cuenta…' : 'Crear cuenta' }} <Icono nombre="flecha-der" :tam="15" /></button>
          </div>
        </form>
      </div>
    </section>
  </div>
</template>

<style scoped>
.registro { display: grid; grid-template-columns: minmax(340px, .72fr) 1.28fr; min-height: 100vh; background: #fff; }
.escena { position: relative; overflow: hidden; color: #fff; background: #141c56; }
.fondo { position: absolute; inset: 0; width: 100%; height: 100%; }
.esc-txt { position: relative; z-index: 1; min-height: 100vh; display: flex; flex-direction: column; padding: 32px 34px; }
.logo { display: flex; align-items: center; gap: 9px; font-weight: 700; font-size: 15px; }
.logo b { color: var(--oro); }
.logo-ico { width: 28px; height: 28px; border-radius: 8px; background: #fff; color: var(--marino-900); display: grid; place-items: center; }
.lema { margin-top: 60px; }
.antet { color: #f6a35d; font-size: 11px; font-weight: 700; letter-spacing: .14em; text-transform: uppercase; margin-bottom: 10px; }
.lema h1 { font-size: 30px; line-height: 1.15; font-weight: 800; letter-spacing: -.02em; }
.bajada { margin-top: 12px; color: #d4d9f2; font-size: 13.5px; max-width: 330px; }
.pasos { margin-top: auto; list-style: none; padding: 14px; display: flex; flex-direction: column; gap: 12px; background: rgba(255,255,255,.1);
  border: 1px solid rgba(255,255,255,.16); border-radius: 12px; backdrop-filter: blur(6px); }
.pasos li { display: flex; gap: 10px; align-items: center; opacity: .6; }
.pasos li.actual, .pasos li.hecho { opacity: 1; }
.pasos span { width: 24px; height: 24px; border-radius: 50%; display: grid; place-items: center; font-size: 12px; font-weight: 700; background: rgba(255,255,255,.18); }
.pasos li.hecho span { background: #22c55e; }
.pasos li.actual span { background: #fff; color: var(--marino-900); }
.pasos b { display: block; font-size: 13px; }
.pasos small { color: #c9d0ee; font-size: 11.5px; }
.panel { position: relative; display: flex; justify-content: center; padding: 44px 36px; overflow-y: auto; }
.tricolor { position: absolute; top: 0; left: 0; right: 0; display: flex; height: 4px; }
.tricolor i { flex: 1; }
.tricolor i:nth-child(1) { background: #f6c400; }
.tricolor i:nth-child(2) { background: #1f3f9a; }
.tricolor i:nth-child(3) { background: #d0202c; }
.caja { width: 100%; max-width: 760px; display: flex; flex-direction: column; gap: 12px; }
.caja h2 { font-size: 24px; font-weight: 800; letter-spacing: -.02em; }
.tipos { display: grid; grid-template-columns: repeat(5, 1fr); gap: 8px; }
.tipo { display: flex; flex-direction: column; align-items: center; gap: 3px; padding: 10px 4px; border: 1px solid var(--borde-fuerte); border-radius: 10px; background: #fff; cursor: pointer; color: var(--texto-2); }
.tipo b { font-size: 12px; }
.tipo small { font-size: 10.5px; color: var(--tenue); text-align: center; }
.tipo.activo { background: var(--primario); border-color: var(--primario); color: #fff; }
.tipo.activo small { color: #cdd7f5; }
.tipo:disabled:not(.activo) { background: #f6f7fa; opacity: .7; cursor: not-allowed; }
.rejilla-3 { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 12px; }
.ancho2 { grid-column: span 2; }
.ancho3 { grid-column: 1 / -1; }
.chips-entrada { display: flex; flex-wrap: wrap; gap: 6px; align-items: center; border: 1px solid var(--borde-fuerte); border-radius: 8px; padding: 6px 8px; }
.chips-entrada input { border: 0 !important; box-shadow: none !important; padding: 3px 4px !important; width: 150px !important; color: var(--primario); }
.ojo { background: transparent; border: 0; cursor: pointer; padding: 4px; color: var(--tenue); display: grid; }
.pie { margin-top: 6px; }
@media (max-width: 900px) { .registro { grid-template-columns: 1fr; } .esc-txt { min-height: 420px; } .rejilla-3 { grid-template-columns: 1fr 1fr; } .tipos { grid-template-columns: repeat(3, 1fr); } }
</style>
