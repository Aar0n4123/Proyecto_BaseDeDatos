// Rutas de la aplicación y control de acceso por rol · Autoría: Nadibeth Buiz
// El guardia redirige al login si no hay sesión y al inicio si el rol no tiene permiso.
// (La protección definitiva la dan el backend y los privilegios de la base; esto evita
//  que la interfaz muestre lo que el rol no puede usar.)
import { createRouter, createWebHistory } from 'vue-router'
import { sesion, type TipoActor } from '@/stores/sesion'
import { buscarReporte } from '@/config/reportes'
import LoginView from '@/views/LoginView.vue'
import AppLayout from '@/layouts/AppLayout.vue'

const router = createRouter({
  history: createWebHistory(import.meta.env.BASE_URL),
  routes: [
    { path: '/login', name: 'login', component: LoginView, meta: { publico: true } },
    {
      path: '/',
      component: AppLayout,
      children: [
        { path: '', name: 'inicio', component: () => import('@/views/InicioView.vue') },
        // Módulo C · Nadibeth Buiz
        { path: 'c/mis-credenciales', component: () => import('@/views/c/MisCredencialesView.vue'), meta: { roles: ['visitante'] } },
        { path: 'c/validador', component: () => import('@/views/c/ValidadorView.vue'), meta: { roles: ['comercio', 'guia'] } },
        { path: 'c/experiencias', component: () => import('@/views/c/ExperienciasView.vue'), meta: { roles: ['visitante', 'guia', 'comercio', 'institucion'] } },
        { path: 'c/guias', component: () => import('@/views/c/BuscadorGuiasView.vue'), meta: { roles: ['visitante'] } },
        { path: 'c/mis-servicios', component: () => import('@/views/c/MisServiciosView.vue'), meta: { roles: ['comercio', 'guia', 'institucion'] } },
        { path: 'c/funcionarios', component: () => import('@/views/c/FuncionariosView.vue'), meta: { roles: ['institucion'] } },
        { path: 'c/bandeja', component: () => import('@/views/c/BandejaFuncionarioView.vue'), meta: { roles: ['funcionario'] } },
        { path: 'c/vistas', component: () => import('@/views/c/VistasCView.vue'), meta: { roles: ['institucion', 'funcionario'] } },
        // Reportes de los tres módulos (cada uno declara sus roles en config/reportes.ts)
        { path: 'reportes/:codigo', component: () => import('@/views/ReporteView.vue'), meta: { reporte: true } },
        // Pantallas de los módulos A y B, hasta que sus autores las entreguen
        { path: 'pendiente/:clave', component: () => import('@/views/EnConstruccionView.vue') },
      ],
    },
    { path: '/:pathMatch(.*)*', redirect: '/' },
  ],
})

router.beforeEach((to) => {
  if (to.meta.publico) {
    return sesion.usuario && to.name === 'login' ? '/' : true
  }
  const usuario = sesion.usuario
  if (!usuario) return { name: 'login' }
  const roles = to.meta.roles as TipoActor[] | undefined
  if (roles && !roles.includes(usuario.tipoActor)) return '/'
  if (to.meta.reporte) {
    const r = buscarReporte(String(to.params.codigo))
    if (!r || !r.roles.includes(usuario.tipoActor)) return '/'
  }
  return true
})

export default router
