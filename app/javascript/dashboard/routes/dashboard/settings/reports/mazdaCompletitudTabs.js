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
    // Mantiene la ruta histórica /reports/completitud y su nombre, para no
    // romper enlaces ya compartidos ni el item existente del sidebar.
    routeName: 'mazda_completitud_reports',
    path: 'completitud',
    labelKey: 'MAZDA_REPORT.TABS.SUMMARY',
  },
  {
    key: 'orders',
    routeName: 'mazda_completitud_orders',
    path: 'completitud/pedidos',
    labelKey: 'MAZDA_REPORT.TABS.ORDERS',
  },
  {
    key: 'advisors',
    routeName: 'mazda_completitud_advisors',
    path: 'completitud/asesores',
    labelKey: 'MAZDA_REPORT.TABS.ADVISORS',
  },
  {
    key: 'advisorComparison',
    routeName: 'mazda_completitud_advisor_comparison',
    path: 'completitud/comparativa-asesores',
    labelKey: 'MAZDA_REPORT.TABS.ADVISOR_COMPARISON',
  },
  {
    key: 'opportunities',
    routeName: 'mazda_completitud_opportunities',
    path: 'completitud/oportunidades',
    labelKey: 'MAZDA_REPORT.TABS.OPPORTUNITIES',
  },
  {
    key: 'live',
    routeName: 'mazda_completitud_live',
    path: 'completitud/salesforce-en-vivo',
    labelKey: 'MAZDA_REPORT.TABS.LIVE',
    // "Salesforce en vivo" son totales que Salesforce ya precalculó al
    // momento de la corrida, no filas que se puedan recortar a un sub-rango
    // después (ver MAZDA_REPORT.LIVE.DESCRIPTION).
    hideDateRange: true,
  },
];

export const MAZDA_COMPLETITUD_ROUTE_NAMES = MAZDA_COMPLETITUD_TABS.map(
  tab => tab.routeName
);
