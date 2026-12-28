import { computed, ref, watch } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import { setColorTheme } from 'dashboard/helper/themeHelper';
import { frontendURL } from 'dashboard/helper/URLHelper';
import { MAZDA_COMPLETITUD_ROUTE_NAMES } from 'dashboard/routes/dashboard/settings/reports/mazdaCompletitudTabs';

// Modo dedicado del informe Mazda Completitud: el sidebar se queda solo con
// sus seis secciones y la plataforma pasa a oscuro, para que se sienta una
// herramienta aparte y no un informe más.
//
// Se deduce de la ruta y no de un interruptor: así recargar no te saca, un
// enlace compartido entra directo, y "Volver" es navegar en vez de apagar
// un estado que podría quedar desincronizado.

// Última ruta fuera del modo dedicado, para saber a dónde devolver. Vive
// fuera del composable porque debe sobrevivir a que el sidebar se
// desmonte y se vuelva a montar durante la navegación.
let lastRouteOutside = null;

// Notas vencidas, para el contador del panel lateral. Vive fuera del
// composable porque el sidebar y el panel de notas son componentes
// distintos: el panel lo actualiza al cargar y el sidebar solo lo lee.
const overdueNotesCount = ref(0);

const isDarkBodyClass = () => document.body.classList.contains('dark');

export function useMazdaFocusedMode() {
  const route = useRoute();
  const router = useRouter();

  const isFocusedMode = computed(() =>
    MAZDA_COMPLETITUD_ROUTE_NAMES.includes(route.name)
  );

  watch(
    () => route.name,
    (name, previousName) => {
      const inside = MAZDA_COMPLETITUD_ROUTE_NAMES.includes(name);
      const wasInside = MAZDA_COMPLETITUD_ROUTE_NAMES.includes(previousName);

      if (!inside) {
        lastRouteOutside = route.fullPath;
        // Al salir se restaura la preferencia real del usuario (la que vive
        // en localStorage), nunca el oscuro que forzamos aquí: si no, salir
        // del informe dejaría toda la plataforma en oscuro para siempre.
        if (wasInside) {
          setColorTheme(
            window.matchMedia('(prefers-color-scheme: dark)').matches
          );
        }
        return;
      }

      // Se fuerza solo al entrar, no en cada navegación interna: así quien
      // prefiera claro puede cambiarlo con el atajo y se respeta mientras
      // siga dentro.
      if (!wasInside && !isDarkBodyClass()) {
        document.body.classList.add('dark');
        document.documentElement.style.setProperty('color-scheme', 'dark');
      }
    },
    { immediate: true }
  );

  // Vuelve a donde estaba el usuario antes de entrar. Si llegó por un
  // enlace compartido o recargó la página no hay nada registrado, así que
  // cae a Conversaciones en vez de dejarlo sin salida.
  const exitFocusedMode = accountId => {
    const fallback = frontendURL(`accounts/${accountId}/dashboard`);
    router.push(lastRouteOutside || fallback);
  };

  return { isFocusedMode, exitFocusedMode, overdueNotesCount };
}
