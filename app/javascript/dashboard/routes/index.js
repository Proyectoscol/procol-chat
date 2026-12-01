import { createRouter, createWebHistory } from 'vue-router';

import { frontendURL } from '../helper/URLHelper';
import dashboard from './dashboard/dashboard.routes';
import store from 'dashboard/store';
import { validateLoggedInRoutes } from '../helper/routeHelpers';
import { isOnOnboardingView } from 'v3/helpers/RouteHelper';
import AnalyticsHelper from '../helper/AnalyticsHelper';

const ONBOARDING_STEPS = ['account_details', 'enrichment'];
const routes = [...dashboard.routes];

// Pedido explicito del usuario: el titulo de la pestana del navegador debe
// reflejar la pantalla abierta (Agenda, Conversaciones, Agenda de hoy) --
// antes quedaba fijo con el nombre de la instalacion durante toda la sesion
// de la SPA (ver app/views/layouts/vueapp.html.erb, solo se renderiza una
// vez en la carga inicial). Nombres de ruta explicitos en vez de inferir por
// el componente para que una ruta nueva no cambie el titulo sin querer.
const CALENDARIO_AGENDA_TODAY_ROUTE = 'calendario_agenda_index';
const CALENDARIO_SCHEDULES_ROUTE = 'calendario_schedules_index';
const CONVERSATION_ROUTE_NAMES = new Set([
  'home',
  'inbox_conversation',
  'inbox_dashboard',
  'conversation_through_inbox',
  'label_conversations',
  'conversations_through_label',
  'team_conversations',
  'conversations_through_team',
  'folder_conversations',
  'conversations_through_folders',
  'conversation_mentions',
  'conversation_through_mentions',
  'conversation_unattended',
  'conversation_through_unattended',
  'conversation_participating',
  'conversation_through_participating',
]);

const titleForRoute = routeName => {
  if (routeName === CALENDARIO_AGENDA_TODAY_ROUTE) return 'Agenda de hoy';
  if (routeName === CALENDARIO_SCHEDULES_ROUTE) return 'Agenda';
  if (CONVERSATION_ROUTE_NAMES.has(routeName)) return 'Conversaciones';
  return null;
};

export const router = createRouter({ history: createWebHistory(), routes });

export const validateAuthenticateRoutePermission = async (to, next) => {
  const { isLoggedIn, getCurrentUser: user } = store.getters;

  if (!isLoggedIn) {
    window.location.assign('/app/login');
    return '';
  }

  const { accounts = [], account_id: accountId } = user;

  if (!accounts.length) {
    if (to.name === 'no_accounts') {
      return next();
    }
    return next(frontendURL('no-accounts'));
  }

  const routeAccountId = Number(to.params?.accountId || accountId);
  const userAccount = accounts.find(a => a.id === routeAccountId);
  const isAdmin = userAccount?.role === 'administrator';
  const isActive = userAccount?.status === 'active';
  const needsOnboarding =
    ONBOARDING_STEPS.includes(userAccount?.onboarding_step) &&
    isAdmin &&
    isActive;

  if (to.name === 'no_accounts' || !to.name) {
    const target = needsOnboarding ? 'onboarding' : 'dashboard';
    return next(frontendURL(`accounts/${routeAccountId}/${target}`));
  }

  if (needsOnboarding && !isOnOnboardingView(to)) {
    return next(frontendURL(`accounts/${routeAccountId}/onboarding`));
  }
  if (!needsOnboarding && isOnOnboardingView(to)) {
    return next(frontendURL(`accounts/${routeAccountId}/dashboard`));
  }

  const nextRoute = validateLoggedInRoutes(to, store.getters.getCurrentUser);
  return nextRoute ? next(frontendURL(nextRoute)) : next();
};

export const initalizeRouter = () => {
  const userAuthentication = store.dispatch('setUser');

  router.beforeEach(async (to, _from, next) => {
    AnalyticsHelper.page(to.name || '', {
      path: to.path,
      name: to.name,
    });

    await userAuthentication;
    await validateAuthenticateRoutePermission(to, next, store);
  });

  router.afterEach(to => {
    const installationName =
      store.getters['globalConfig/get']?.installationName || 'Chatwoot';
    document.title = titleForRoute(to.name) || installationName;
  });
};

export default router;
