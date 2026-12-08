// Rutas de la aplicación y control de acceso por rol · Autoría: Nadibeth Buiz
// Cada ruta declara su título, sus migas y el texto del buscador (meta). El guardia manda al
// login si no hay sesión y al inicio si el rol no tiene permiso. (La protección definitiva la
// dan el backend y los privilegios de la base; esto evita mostrar lo que el rol no puede usar.)
import { createRouter, createWebHistory } from 'vue-router'
import { sesion, type TipoActor } from '@/stores/sesion'
import { buscarReporte } from '@/config/reportes'
import LoginView from '@/views/LoginView.vue'
import AppLayout from '@/layouts/AppLayout.vue'

type R = TipoActor[]
const OFERENTES: R = ['comercio', 'guia', 'institucion']

const router = createRouter({
  history: createWebHistory(import.meta.env.BASE_URL),
  scrollBehavior: () => ({ top: 0 }),
  routes: [
    { path: '/login', name: 'login', component: LoginView, meta: { publico: true } },
    { path: '/registro', name: 'registro', component: () => import('@/views/RegistroView.vue'), meta: { publico: true } },
    {
      path: '/',
      component: AppLayout,
      children: [
        { path: '', name: 'inicio', component: () => import('@/views/InicioView.vue'), meta: { titulo: 'Inicio', miga: 'Inicio' } },
        // ---------------- Módulo C · Nadibeth Buiz
        { path: 'c/perfil', component: () => import('@/views/c/PerfilVisitanteView.vue'),
          meta: { roles: ['visitante'], titulo: 'Mi perfil', miga: 'Inicio / Mi perfil' } },
        { path: 'c/mi-ficha', component: () => import('@/views/c/MiFichaView.vue'),
          meta: { roles: ['comercio', 'guia', 'institucion', 'funcionario'], titulo: 'Mi ficha', miga: 'Inicio / Perfil', buscar: false } },
        { path: 'c/guias', component: () => import('@/views/c/GuiasView.vue'),
          meta: { roles: ['visitante'], titulo: 'Guías para tu ruta', miga: 'Explorar / Guías', buscar: 'Buscar guía por nombre o idioma' } },
        { path: 'c/servicios', component: () => import('@/views/c/ServiciosView.vue'),
          meta: { roles: OFERENTES, titulo: 'Servicios publicados', miga: 'Inicio / Servicios', buscar: 'Buscar servicio o código' } },
        { path: 'c/experiencias', component: () => import('@/views/c/ExperienciasView.vue'),
          meta: { roles: ['visitante', 'comercio', 'guia', 'institucion'], titulo: 'Experiencias promocionales', miga: 'Inicio / Experiencias', buscar: 'Buscar experiencia, ruta o guía' } },
        { path: 'c/experiencias/nueva', component: () => import('@/views/c/NuevaExperienciaView.vue'),
          meta: { roles: ['comercio', 'guia'], titulo: 'Nueva experiencia promocional', miga: 'Experiencias / Nueva', buscar: false } },
        { path: 'c/credenciales', component: () => import('@/views/c/CredencialesView.vue'),
          meta: { roles: ['visitante'], titulo: 'Credenciales', miga: 'Inicio / Credenciales', buscar: 'Buscar hito o servicio' } },
        { path: 'c/validador', component: () => import('@/views/c/ValidadorView.vue'),
          meta: { roles: ['comercio', 'guia'], titulo: 'Validador de credenciales', miga: 'Inicio / Validar credenciales', buscar: false } },
        { path: 'c/funcionarios', component: () => import('@/views/c/FuncionariosView.vue'),
          meta: { roles: ['institucion'], titulo: 'Funcionarios y enlace', miga: 'Inicio / Funcionarios', buscar: 'Buscar por cédula o nombre' } },
        { path: 'c/bandeja', component: () => import('@/views/c/BandejaView.vue'),
          meta: { roles: ['funcionario'], titulo: 'Bandeja de trabajo', miga: 'Bandeja', buscar: 'Buscar incidencia, hito o tramo' } },
        { path: 'c/vistas', component: () => import('@/views/c/VistasCView.vue'),
          meta: { roles: ['admin', 'institucion', 'funcionario'], titulo: 'Vistas del módulo C', miga: 'Reportes / Vistas', buscar: false } },
        // ---------------- Módulo A · Stephany Trias
        { path: 'a/explorar', component: () => import('@/views/a/HitosView.vue'),
          meta: { roles: ['visitante', 'guia'], titulo: 'Explorar hitos', miga: 'Explorar / Hitos', buscar: false } },
        { path: 'a/hitos', component: () => import('@/views/a/HitosView.vue'),
          meta: { roles: ['institucion', 'admin'], titulo: 'Hitos y ficha integral', miga: 'Módulo A / Hitos', buscar: false } },
        { path: 'a/agenda', component: () => import('@/views/a/EventosView.vue'),
          meta: { roles: ['visitante', 'guia'], titulo: 'Agenda cultural', miga: 'Explorar / Agenda', buscar: false } },
        { path: 'a/eventos', component: () => import('@/views/a/EventosView.vue'),
          meta: { roles: ['institucion', 'admin'], titulo: 'Eventos culturales', miga: 'Módulo A / Eventos', buscar: false } },
        { path: 'a/recorridos', component: () => import('@/views/a/RecorridosView.vue'),
          meta: { roles: ['visitante'], titulo: 'Mis recorridos', miga: 'Explorar / Recorridos', buscar: false } },
        { path: 'a/visitas', component: () => import('@/views/a/VisitasView.vue'),
          meta: { roles: ['visitante'], titulo: 'Mis visitas', miga: 'Explorar / Visitas', buscar: false } },
        { path: 'a/valoraciones', component: () => import('@/views/a/ValoracionesView.vue'),
          meta: { roles: ['visitante', 'institucion'], titulo: 'Valoraciones', miga: 'Explorar / Valoraciones', buscar: false } },
        { path: 'a/territorio', component: () => import('@/views/a/TerritorioView.vue'),
          meta: { roles: ['admin'], titulo: 'División territorial', miga: 'Módulo A / Territorio', buscar: false } },
        { path: 'a/categorias', component: () => import('@/views/a/CategoriasView.vue'),
          meta: { roles: ['admin'], titulo: 'Catálogo de categorías', miga: 'Módulo A / Categorías', buscar: false } },
        { path: 'a/anclajes', component: () => import('@/views/a/AnclajesView.vue'),
          meta: { roles: ['admin'], titulo: 'Anclajes de realidad aumentada', miga: 'Módulo A / Anclajes RA', buscar: false } },
        // ---------------- Módulo B · Aaron Rojas
        { path: 'b/rutas', name: 'b-rutas', component: () => import('@/views/b/RutasView.vue'),
          meta: { roles: ['visitante', 'admin', 'guia', 'institucion', 'comercio', 'funcionario'], titulo: 'Rutas, consultas y calculadora', miga: 'Módulo B / Rutas', buscar: 'Buscar ruta, estado, municipio o categoría' } },
        { path: 'b/red-vial', name: 'b-red-vial', component: () => import('@/views/b/RedVialParadasView.vue'),
          meta: { roles: ['admin', 'funcionario', 'institucion', 'guia', 'visitante', 'comercio'], titulo: 'Red vial y paradas', miga: 'Módulo B / Red vial y paradas', buscar: 'Buscar vía, tramo, nodo o parada' } },
        { path: 'b/incidencias', name: 'b-incidencias', component: () => import('@/views/b/IncidenciasView.vue'),
          meta: { roles: ['visitante', 'guia', 'comercio', 'institucion', 'funcionario', 'admin'], titulo: 'Incidencias y prórrogas', miga: 'Módulo B / Incidencias', buscar: 'Buscar por código, hito, tramo, narrativa o gestor' } },
        { path: 'b/notificaciones', name: 'b-notificaciones', component: () => import('@/views/b/NotificacionesView.vue'),
          meta: { roles: ['visitante', 'guia', 'comercio', 'institucion', 'funcionario', 'admin'], titulo: 'Centro de notificaciones', miga: 'Módulo B / Notificaciones', buscar: 'Buscar por título, mensaje o tipo de alerta' } },
        // ---------------- Seguridad y Auditoría · Aaron Rojas
        { path: 'auditoria/bitacora', name: 'bitacora', component: () => import('@/views/seguridad/BitacoraView.vue'),
          meta: { roles: ['admin', 'auditor'], titulo: 'Bitácora de auditoría', miga: 'Seguridad / Bitácora', buscar: false } },
        // ---------------- Reportes de los tres módulos (cada uno declara sus roles en config/reportes.ts)
        { path: 'reportes', component: () => import('@/views/ReportesView.vue'),
          meta: { roles: ['visitante', 'comercio', 'guia', 'institucion', 'funcionario', 'admin'], titulo: 'Reportes', miga: 'Inicio / Reportes', buscar: 'Buscar reporte' } },
        { path: 'reportes/:codigo', component: () => import('@/views/ReporteView.vue'), meta: { reporte: true, buscar: false } },
        // ---------------- Pantallas de los módulos A y B, hasta que sus autores las entreguen
        { path: 'pendiente/:clave', component: () => import('@/views/EnConstruccionView.vue'), meta: { titulo: 'En construcción', miga: 'Inicio', buscar: false } },
        // Direcciones de la versión anterior
        { path: 'c/mis-credenciales', redirect: '/c/credenciales' },
        { path: 'c/mis-servicios', redirect: '/c/servicios' },
        { path: 'c/validador-credenciales', redirect: '/c/validador' },
      ],
    },
    { path: '/:pathMatch(.*)*', redirect: '/' },
  ],
})

router.beforeEach((to) => {
  if (to.meta.publico) {
    return sesion.usuario ? '/' : true
  }
  if (sesion.vencida()) {
    sesion.cerrar()
    return { name: 'login', query: { expirada: '1' } }
  }
  const usuario = sesion.usuario
  if (!usuario) return { name: 'login' }
  if (to.name === 'inicio' && usuario.tipoActor === 'funcionario') return '/c/bandeja'
  if (to.name === 'inicio' && (usuario.tipoActor === 'admin' || usuario.tipoActor === 'auditor')) return '/auditoria/bitacora'
  const roles = to.meta.roles as TipoActor[] | undefined
  if (roles && !roles.includes(usuario.tipoActor)) {
    return usuario.tipoActor === 'auditor' ? '/auditoria/bitacora' : '/'
  }
  if (to.meta.reporte) {
    const r = buscarReporte(String(to.params.codigo))
    if (!r || !r.roles.includes(usuario.tipoActor)) return '/reportes'
    to.meta.titulo = r.titulo
    to.meta.miga = `Reportes / ${r.codigo.toUpperCase()}`
  }
  return true
})

export default router
