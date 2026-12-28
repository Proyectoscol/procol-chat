/**
 * Fuente única de las secciones del informe Mazda Completitud.
 *
 * Las consumen tres sitios que antes habrían tenido que repetir la misma
 * lista y desincronizarse: reports.routes.js (define una ruta por sección),
 * Sidebar.vue (las pinta como hijas de "Mazda Completitud") y
 * MazdaCompletitudReport.vue (decide qué panel mostrar según la ruta activa).
 *
 * El orden de este arreglo es el orden en el que salen en el sidebar.
 */
export const MAZDA_COMPLETITUD_TABS = [
  {
    key: 'summary',
    icon: 'i-lucide-layout-dashboard',
    // Mantiene la ruta histórica /reports/completitud y su nombre, para no
    // romper enlaces ya compartidos ni el item existente del sidebar.
    routeName: 'mazda_completitud_reports',
    path: 'completitud',
    labelKey: 'MAZDA_REPORT.TABS.SUMMARY',
  },
  {
    key: 'orders',
    icon: 'i-lucide-package',
    routeName: 'mazda_completitud_orders',
    path: 'completitud/pedidos',
    labelKey: 'MAZDA_REPORT.TABS.ORDERS',
  },
  {
    key: 'advisors',
    icon: 'i-lucide-users',
    routeName: 'mazda_completitud_advisors',
    path: 'completitud/asesores',
    labelKey: 'MAZDA_REPORT.TABS.ADVISORS',
  },
  {
    key: 'advisorComparison',
    icon: 'i-lucide-scale',
    routeName: 'mazda_completitud_advisor_comparison',
    path: 'completitud/comparativa',
    labelKey: 'MAZDA_REPORT.TABS.ADVISOR_COMPARISON',
  },
  {
    key: 'opportunities',
    icon: 'i-lucide-clipboard-check',
    routeName: 'mazda_completitud_opportunities',
    path: 'completitud/oportunidades',
    labelKey: 'MAZDA_REPORT.TABS.OPPORTUNITIES',
  },
  {
    key: 'live',
    icon: 'i-lucide-gauge',
    routeName: 'mazda_completitud_live',
    path: 'completitud/msi-nps',
    labelKey: 'MAZDA_REPORT.TABS.LIVE',
    // "Salesforce en vivo" son totales que Salesforce ya precalculó al
    // momento de la corrida, no filas que se puedan recortar a un sub-rango
    // después (ver MAZDA_REPORT.LIVE.DESCRIPTION).
    hideDateRange: true,
  },
  {
    key: 'notes',
    icon: 'i-lucide-sticky-note',
    routeName: 'mazda_completitud_notes',
    path: 'completitud/notas',
    labelKey: 'MAZDA_REPORT.TABS.NOTES',
    // Las notas son un histórico propio, no una foto del rango elegido
    // arriba: la fecha de cada una ya quedó congelada al crearla.
    hideDateRange: true,
  },
];

export const MAZDA_COMPLETITUD_ROUTE_NAMES = MAZDA_COMPLETITUD_TABS.map(
  tab => tab.routeName
);
