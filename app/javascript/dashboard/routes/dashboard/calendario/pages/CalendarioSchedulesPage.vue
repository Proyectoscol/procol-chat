<script setup>
import { ref, computed, onMounted, onUnmounted, nextTick, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import { useStore, useMapGetter } from 'dashboard/composables/store';
import { frontendURL, conversationUrl } from 'dashboard/helper/URLHelper';
import TabBar from 'dashboard/components-next/tabbar/TabBar.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import MultiSelect from 'dashboard/components-next/filter/inputs/MultiSelect.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import AppointmentFormModal from '../components/AppointmentFormModal.vue';
import RescheduleAppointmentModal from '../components/RescheduleAppointmentModal.vue';
import CancelAppointmentModal from '../components/CancelAppointmentModal.vue';
import AppointmentDetailModal from '../components/AppointmentDetailModal.vue';
import AppointmentRow from '../components/AppointmentRow.vue';
import OpenAgendaPanel from '../components/OpenAgendaPanel.vue';
import WaitlistPanel from '../components/WaitlistPanel.vue';
import WaitlistQuickBookPopover from '../components/WaitlistQuickBookPopover.vue';
import {
  dateKeyInColombia,
  formatDateOnlyEs,
  hourInColombia,
} from '../helpers/calendarioDateTime';
import {
  GRID_COLUMNS_CLASS,
  GRID_FONT_CLASS,
  GRID_HEADER_ROW_CLASS,
  GRID_HEADER_CELL_CLASS,
} from '../helpers/excelGridStyles';

const { t } = useI18n();
const store = useStore();
const router = useRouter();

const PAGE_SIZE = 10;
const WINDOW_ORDER = { morning: 0, afternoon: 1, full_day: 2 };
// Mismo corte que ya usaba defaultTimeForWindow (abajo) como hora sugerida
// al agendar en la tarde -- el OpenDay no guarda una hora de corte real, asi
// que se reutiliza esa misma convencion para decidir a que ventana
// pertenece cada cita cuando el profesional tiene manana Y tarde abiertas
// el mismo dia (antes, ambas tarjetas mostraban TODAS las citas del dia).
const AFTERNOON_START_HOUR = 14;

const professionals = useMapGetter('calendarioProfessionals/getProfessionals');
const openDays = useMapGetter('calendarioOpenDays/getOpenDays');
const waitlistEntries = useMapGetter(
  'calendarioWaitlistEntries/getWaitlistEntries'
);
const appointments = useMapGetter('calendarioAppointments/getAppointments');
const accountId = useMapGetter('getCurrentAccountId');
const services = useMapGetter('calendarioServices/getServices');
const payers = useMapGetter('calendarioPayers/getPayers');
const specialties = useMapGetter('calendarioSpecialties/getSpecialties');

// Acota la lista de pestanas de profesional por especialidad -- pedido
// explicito del usuario: "para que no me tenga una lista larga de
// doctores, sino que literalmente esté cambiando entre especialidad".
// Select simple (no multi) porque la idea es alternar entre UNA
// especialidad a la vez, no combinar varias.
const selectedSpecialtyId = ref('');
const specialtyFilterOptions = computed(() => [
  { value: '', label: t('CALENDARIO.SCHEDULES.FILTERS.SPECIALTY_ALL') },
  ...specialties.value.map(specialty => ({
    value: specialty.id,
    label: specialty.name,
  })),
]);
// Un profesional archivado (active: false) no aparece como pestaña aqui --
// pedido explicito del usuario: "al archivarlos ya no me los muestre en
// agendas". Sus citas/dias abiertos pasados no se borran, solo deja de
// poder gestionarselas desde esta pantalla.
const filteredProfessionals = computed(() => {
  const activeProfessionals = professionals.value.filter(p => p.active);
  return selectedSpecialtyId.value
    ? activeProfessionals.filter(
        p => p.specialty_id === selectedSpecialtyId.value
      )
    : activeProfessionals;
});

// El profesional ya se elige con las pestanas -- estos filtros se combinan
// con eso (ej. Dr. Corrales + Control + Particular) para poder armar vistas
// cruzadas sin salir de la pestana del profesional.
// Servicio es seleccion UNICA (no multi) a proposito: cuando Agendas esta
// expandida, este mismo valor se comparte con el filtro de la lista de
// espera en ambos sentidos -- cambiar en cualquiera de los dos lados
// cambia el otro (pedido explicito del usuario), algo que no es posible de
// forma simple con un multi-select de un lado y un select simple del otro.
const selectedServiceId = ref('');
const selectedPayers = ref([]);
const serviceFilterOptions = computed(() => [
  { value: '', label: t('CALENDARIO.SCHEDULES.FILTERS.SERVICE_ALL') },
  ...services.value.map(service => ({
    value: service.id,
    label: service.name,
  })),
]);
const payerFilterOptions = computed(() =>
  payers.value.map(payer => ({ id: payer.id, name: payer.name }))
);
const matchesFilters = appointment => {
  if (
    selectedServiceId.value &&
    appointment.service_id !== selectedServiceId.value
  ) {
    return false;
  }
  if (
    selectedPayers.value.length &&
    !selectedPayers.value.some(p => p.id === appointment.payer_id)
  ) {
    return false;
  }
  return true;
};

const activeProfessionalId = ref(null);
const visibleCount = ref(PAGE_SIZE);

const showFormModal = ref(false);
const presetContact = ref(null);
const presetServiceId = ref(null);
const presetProfessionalId = ref(null);
const presetStartsAt = ref(null);

const showRescheduleModal = ref(false);
const reschedulingAppointment = ref(null);
const showCancelModal = ref(false);
const cancellingAppointment = ref(null);
const showDeleteModal = ref(false);
const deletingAppointment = ref(null);
const showDetailModal = ref(false);
const selectedAppointmentId = ref(null);

const showOpenAgendaPanel = ref(false);
const showWaitlistPanel = ref(false);
const updatingAppointmentId = ref(null);
const bottomSentinel = ref(null);
// Oculta la tarjeta de dias hasta que el scroll-al-fondo (ver mas abajo) ya
// este aplicado -- pedido explicito del usuario: antes se veia la pagina
// cargar desde arriba (lo mas antiguo visible) y LUEGO saltar/arrastrarse
// hacia abajo una vez terminaba el fetch, como un bug. Ocultando el
// contenido hasta despues de fijar el scroll, lo primero que se ve ya esta
// en la posicion correcta -- no hay salto visible.
const contentReady = ref(false);
// Gate independiente de los flags compartidos de Vuex (openDaysUiFlags/
// appointmentsUiFlags) -- SOLO lo controla esta pagina (fetchForActiveProfessional
// mas abajo). Antes el v-if de la tarjeta de dias usaba esos flags
// directamente: cualquier OTRO componente que dispare esos mismos modulos
// (ej. AppointmentFormContent pidiendo calendarioOpenDays/get para resaltar
// dias con agenda abierta en su mini-calendario) destruia y volvia a montar
// la tarjeta entera, perdiendo el scroll -- confirmado en vivo (scrollTop
// 5332 -> 0 con un solo click en "Agregar cita"). Con este ref local, abrir
// el modal ya no toca el gate de la pagina.
const isInitialLoading = ref(true);

// --- Agendar rapido desde la lista de espera (modo expandido) -----------
// "Expandir" pone la lista de espera al lado de las agendas (en vez de
// como drawer superpuesto) y habilita "armar" una entrada para colocarla
// directamente sobre un dia ya abierto, sin pasar por el modal completo.
const isExpanded = ref(false);
const armedEntry = ref(null);
const openQuickBookWindow = ref(null);
const inlineWaitlistRef = ref(null);

const cancelArming = () => {
  armedEntry.value = null;
  openQuickBookWindow.value = null;
};
// Cambiar de profesional o colapsar la vista mientras algo esta armado lo
// cancela -- evita terminar agendando a alguien bajo el profesional
// equivocado.
watch(activeProfessionalId, cancelArming);
watch(isExpanded, cancelArming);

// "Expandir" es un modo de enfoque real -- pedido explicito del usuario:
// nada de sidebar, pestanas de Calendario, especialidad, servicio ni
// estadisticas, solo los dias abiertos y la lista de espera. Se saca del
// flujo normal del layout con Teleport a <body> (nadie en este codebase
// tiene ya un mecanismo para ocultar el sidebar global, y agregar uno
// nuevo en Dashboard.vue hubiera sido mucho mas invasivo que esto) y se
// bloquea el scroll de la pagina de atras mientras esta activo.
watch(isExpanded, expanded => {
  document.body.style.overflow = expanded ? 'hidden' : '';
});
onUnmounted(() => {
  document.body.style.overflow = '';
});

const pendingWaitlistCount = computed(() => waitlistEntries.value.length);

const activeProfessionalName = computed(
  () =>
    professionals.value.find(p => p.id === activeProfessionalId.value)?.name ||
    ''
);

const tabs = computed(() =>
  filteredProfessionals.value.map(professional => ({
    id: professional.id,
    label: professional.name,
  }))
);
const activeTabIndex = computed(() =>
  Math.max(
    0,
    filteredProfessionals.value.findIndex(
      p => p.id === activeProfessionalId.value
    )
  )
);

// Al cambiar de especialidad, si el profesional activo ya no esta en la
// lista acotada, salta al primero de la nueva lista -- sin esto, la pestana
// "activa" (por indice) podria terminar marcando un profesional distinto al
// que en realidad se esta mostrando.
watch(selectedSpecialtyId, () => {
  if (
    filteredProfessionals.value.length &&
    !filteredProfessionals.value.some(p => p.id === activeProfessionalId.value)
  ) {
    activeProfessionalId.value = filteredProfessionals.value[0].id;
  }
});

// Cuantos OpenDay distintos hay para una misma fecha -- si el profesional
// abrio manana Y tarde el mismo dia, hay que repartir las citas entre las
// dos tarjetas; si solo abrio una ventana (el caso normal), esa tarjeta
// sigue mostrando TODAS las citas del dia sin importar la hora, como
// siempre (un "full_day" o una unica ventana no deberia perder una cita
// por caer "del lado equivocado" de AFTERNOON_START_HOUR).
const openDayWindowCountByDate = computed(() => {
  const counts = new Map();
  openDays.value.forEach(openDay => {
    counts.set(openDay.date, (counts.get(openDay.date) || 0) + 1);
  });
  return counts;
});

const appointmentMatchesWindow = (appointment, timeWindow) => {
  if (timeWindow === 'full_day') return true;
  const hour = hourInColombia(appointment.starts_at);
  return timeWindow === 'afternoon'
    ? hour >= AFTERNOON_START_HOUR
    : hour < AFTERNOON_START_HOUR;
};

const allAppointmentsForOpenDay = openDay => {
  const sameDateWindowCount =
    openDayWindowCountByDate.value.get(openDay.date) || 0;
  const forThisDate = appointments.value.filter(
    a => dateKeyInColombia(a.starts_at) === openDay.date
  );
  const scoped =
    sameDateWindowCount > 1
      ? forThisDate.filter(a =>
          appointmentMatchesWindow(a, openDay.time_window)
        )
      : forThisDate;
  return scoped.sort((a, b) => new Date(a.starts_at) - new Date(b.starts_at));
};

const appointmentsForOpenDay = openDay =>
  allAppointmentsForOpenDay(openDay).filter(matchesFilters);

// Bug real reportado por el usuario 2026-11-27: cuando un profesional solo
// abre UNA ventana ese dia (el caso normal), esa unica tarjeta muestra
// TODAS las citas sin importar la hora (a proposito, ver comentario de
// appointmentMatchesWindow mas arriba) -- pero el encabezado de la tarjeta
// seguia mostrando la etiqueta de esa UNICA ventana ("Mañana"), aunque
// adentro hubiera citas de la tarde. Subagrupar SIEMPRE por la hora real de
// cada cita (no por el time_window del OpenDay) resuelve el problema de
// raiz y de paso cumple el pedido de organizacion: "que aparezca debajo de
// cada profesional lo que es manana y lo que es tarde".
const splitByTimeOfDay = openDay => {
  const list = appointmentsForOpenDay(openDay);
  const morning = list.filter(
    a => hourInColombia(a.starts_at) < AFTERNOON_START_HOUR
  );
  const afternoon = list.filter(
    a => hourInColombia(a.starts_at) >= AFTERNOON_START_HOUR
  );
  return { morning, afternoon };
};

// Distingue "de verdad no hay citas" de "hay citas pero los filtros las
// esconden" -- sin esto, un dia con citas que no calzan con el filtro
// mostraria por error "Agenda abierta, todavia sin citas".
const isHiddenByFilters = openDay =>
  allAppointmentsForOpenDay(openDay).length > 0 &&
  appointmentsForOpenDay(openDay).length === 0;

// Un mismo dia puede tener dos OpenDay (manana + tarde) -- se agrupan bajo
// un solo encabezado de fecha con una sub-seccion por franja, en vez de dos
// tarjetas sueltas que repiten la fecha. Orden ascendente (mas antiguo
// arriba, mas reciente abajo) a proposito -- la asistente viene del Excel,
// donde siempre trabajo asi, y cambiarle el sentido del scroll le
// rompería el habito. Lo "reciente primero" se logra mostrando solo la
// cola mas nueva del arreglo y arrancando la pagina con scroll al fondo
// (ver fetchForActiveProfessional), no invirtiendo el orden.
const windowLabel = timeWindow =>
  t(`CALENDARIO.SCHEDULES.TIME_WINDOW.${timeWindow.toUpperCase()}`);

const groupedByDate = computed(() => {
  const groups = new Map();
  openDays.value.forEach(openDay => {
    if (!groups.has(openDay.date)) groups.set(openDay.date, []);
    groups.get(openDay.date).push(openDay);
  });
  return [...groups.entries()]
    .map(([date, entries]) => {
      const sorted = [...entries].sort(
        (a, b) => WINDOW_ORDER[a.time_window] - WINDOW_ORDER[b.time_window]
      );
      const withNotes = sorted.filter(openDay => openDay.notes);
      // Pedido explicito del usuario: la nota se ve junto a la fecha, no
      // escondida bajo cada franja -- si hay mas de una franja con nota
      // distinta ese mismo dia, se antepone la franja para no perderla.
      const dateNotes =
        withNotes.length > 1
          ? withNotes
              .map(
                openDay =>
                  `${windowLabel(openDay.time_window)}: ${openDay.notes}`
              )
              .join(' · ')
          : withNotes[0]?.notes || '';
      return { date, openDaysForDate: sorted, dateNotes };
    })
    .sort((a, b) => a.date.localeCompare(b.date));
});

// Cola del arreglo (las fechas mas nuevas) -- "cargar mas" extiende hacia
// atras y el boton vive arriba de la lista, no abajo.
const visibleDateGroups = computed(() =>
  groupedByDate.value.slice(-visibleCount.value)
);
const hasMoreOpenDays = computed(
  () => visibleCount.value < groupedByDate.value.length
);

// Limite inferior (mas antiguo) de lo que esta cargado de appointments para
// este profesional -- ver fetchForActiveProfessional/loadMore. null = nada
// cargado todavia.
const appointmentsFetchedSince = ref(null);

const dateFromDateKey = dateKey => {
  const [y, m, d] = dateKey.split('-').map(Number);
  return new Date(y, m - 1, d);
};

// La fecha mas antigua que hace falta tener cargada en appointments para
// que la porcion VISIBLE de dias (ver visibleDateGroups) tenga sus citas --
// null si todavia no hay ningun dia abierto.
const earliestNeededDate = () => {
  const earliestVisible = groupedByDate.value.slice(-visibleCount.value)[0];
  return earliestVisible ? dateFromDateKey(earliestVisible.date) : null;
};

// "Cargar mas" extiende la ventana visible hacia atras -- si eso saca a la
// luz dias mas antiguos que lo que appointments ya tiene cargado, pide ESE
// tramo nuevo nada mas (no vuelve a pedir todo desde cero, ver
// extendRange) antes de dejar ver los dias nuevos.
const loadMore = async () => {
  visibleCount.value += PAGE_SIZE;
  const needed = earliestNeededDate();
  if (!needed || !appointmentsFetchedSince.value) return;
  if (needed >= appointmentsFetchedSince.value) return;

  const until = new Date(appointmentsFetchedSince.value);
  const since = new Date(needed);
  since.setDate(since.getDate() - 1);
  appointmentsFetchedSince.value = since;

  await store.dispatch('calendarioAppointments/extendRange', {
    since: since.toISOString(),
    until: until.toISOString(),
    professionalId: activeProfessionalId.value,
  });
};

// Pedido explicito del usuario: la fila de fecha de HOY debe resaltarse en
// rojo para distinguirla de un vistazo entre todos los dias listados.
const isToday = dateKey =>
  dateKey === dateKeyInColombia(new Date().toISOString());

const formatOpenDayDate = dateString =>
  formatDateOnlyEs(dateString, {
    weekday: 'long',
    day: 'numeric',
    month: 'long',
    year: 'numeric',
  });

const openConversation = appointment => {
  if (!appointment.conversation_id) return;
  router.push(
    frontendURL(
      conversationUrl({
        accountId: accountId.value,
        id: appointment.conversation_id,
      })
    )
  );
};

const resetPresets = () => {
  presetContact.value = null;
  presetServiceId.value = null;
  presetProfessionalId.value = null;
  presetStartsAt.value = null;
};

// Unica puerta de entrada para crear una cita -- cada tarjeta de dia abierto
// trae su propio boton "Agregar cita", a proposito no hay un boton generico
// en la parte superior: crear sin pasar por un dia abierto desordenaria la
// vista que reemplaza al Excel.
const openCreateForOpenDay = openDay => {
  resetPresets();
  const [y, m, d] = openDay.date.split('-').map(Number);
  presetStartsAt.value = new Date(y, m - 1, d, 8, 0);
  presetProfessionalId.value = openDay.professional_id;
  showFormModal.value = true;
};

const closeFormModal = () => {
  showFormModal.value = false;
};

// Idea del usuario (ideas.txt #8): la hora de la cita nueva no hay que
// escogerla -- lo mas util es que empiece justo cuando termina la anterior,
// mismo profesional. La duracion de la nueva la pone el servicio que se
// elija en el formulario (set_ends_at_from_service), por eso solo se
// precarga el inicio, nunca el fin.
const openQuickBookAfter = appointment => {
  resetPresets();
  presetProfessionalId.value = appointment.professional_id;
  presetStartsAt.value = new Date(appointment.ends_at);
  showFormModal.value = true;
};

const openRescheduleModal = appointment => {
  reschedulingAppointment.value = appointment;
  showRescheduleModal.value = true;
};
const closeRescheduleModal = () => {
  showRescheduleModal.value = false;
};

const openCancelModal = appointment => {
  cancellingAppointment.value = appointment;
  showCancelModal.value = true;
};
const closeCancelModal = () => {
  showCancelModal.value = false;
};

const openDeleteModal = appointment => {
  deletingAppointment.value = appointment;
  showDeleteModal.value = true;
};
const closeDeleteModal = () => {
  showDeleteModal.value = false;
};
// Borrado definitivo -- a diferencia de cancelar, nunca manda ninguna
// notificacion al paciente. Pedido explicito del usuario para corregir
// citas duplicadas creadas por error humano.
const confirmDelete = async () => {
  try {
    await store.dispatch(
      'calendarioAppointments/delete',
      deletingAppointment.value.id
    );
    useAlert(t('CALENDARIO.APPOINTMENTS.DELETE_SUCCESS'));
  } catch (error) {
    useAlert(
      error?.response?.data?.error || t('CALENDARIO.APPOINTMENTS.DELETE_ERROR')
    );
  } finally {
    closeDeleteModal();
  }
};

const openDetailModal = appointment => {
  selectedAppointmentId.value = appointment.id;
  showDetailModal.value = true;
};
const closeDetailModal = () => {
  showDetailModal.value = false;
};

// Antes esto pedia SIEMPRE un rango fijo de 4 anios (-3/+1) de appointments
// sin importar cuanto se fuera a mostrar -- para un profesional con mucho
// historial (encontrado en auditoria real: 1592 citas, 1.08MB, 2.6s solo en
// esa llamada, y esa carga pesada competia por los mismos hilos de Ruby con
// el resto de requests del montaje de la pagina, demorando TODO -- "inboxes"
// y "teams" tambien aparecian en 1-2s en el mismo momento). Pedido explicito
// del usuario: "si mas bien buscamos primeramente lo mas reciente". Ahora
// open_days (barato, sin filtro de fecha, ~30KB) se pide primero, y de ahi
// se calcula la fecha mas antigua que hace falta para los ultimos
// PAGE_SIZE dias visibles -- appointments solo pide ESE tramo angosto al
// entrar. "Cargar mas" (ver loadMore) extiende hacia atras pidiendo tramos
// adicionales, nunca todo el historico de una sola vez.
const fetchForActiveProfessional = async () => {
  const professionalId = activeProfessionalId.value;
  if (!professionalId) return;
  isInitialLoading.value = true;
  visibleCount.value = PAGE_SIZE;
  contentReady.value = false;
  appointmentsFetchedSince.value = null;

  await store.dispatch('calendarioOpenDays/get', { professionalId });

  const until = new Date();
  until.setFullYear(until.getFullYear() + 1);
  const needed = earliestNeededDate();
  const since = needed || new Date();
  if (!needed) since.setDate(since.getDate() - 90);
  since.setDate(since.getDate() - 1);
  appointmentsFetchedSince.value = since;

  await Promise.all([
    store.dispatch('calendarioAppointments/getRange', {
      since: since.toISOString(),
      until: until.toISOString(),
      professionalId,
    }),
    // Se necesita aqui (no solo cuando se abre el panel) para que el
    // mensaje vacio de "sin agenda abierta" pueda distinguir "de verdad no
    // hay nada" de "no hay agenda todavia, pero SI hay gente esperando" --
    // ej. Maria (Urodinamia) tiene 0 dias abiertos pero 109 en espera, y
    // antes el mensaje no lo dejaba ver.
    store.dispatch('calendarioWaitlistEntries/get', { professionalId }),
  ]);

  // Al entrar (o cambiar de profesional) el scroll arranca mostrando lo mas
  // reciente -- igual que la chica lo ve siempre en el Excel -- pero el
  // orden de la lista se mantiene antiguo-arriba/reciente-abajo para poder
  // seguir haciendo scroll hacia arriba y ver fechas pasadas.
  // behavior: 'instant' (no 'smooth'/'auto') + contentReady recien despues
  // de fijarlo: asi el navegador nunca pinta el contenido en la posicion
  // vieja (arriba) antes de saltar -- lo primero visible ya es lo correcto.
  nextTick(() => {
    bottomSentinel.value?.scrollIntoView({ block: 'end', behavior: 'instant' });
    contentReady.value = true;
    isInitialLoading.value = false;
  });
};

// Version "suave" de refresco -- la usan el auto-refresh cada 2 minutos, el
// boton de refresco manual, y los handlers de crear/cancelar/cambiar estado.
// A proposito NO toca visibleCount, NO fuerza scrollIntoView, y NO prende
// isInitialLoading -- el store ya deja todo in-place (addAppointment/
// editAppointment, ver store module), asi que un refetch de fondo solo
// necesita traer datos nuevos (de la OTRA pestana, por ejemplo) sin
// perturbar la posicion de scroll ni el estado ya montado.
const isSoftRefreshing = ref(false);
const softRefresh = async () => {
  const professionalId = activeProfessionalId.value;
  if (!professionalId || isSoftRefreshing.value) return;
  isSoftRefreshing.value = true;
  try {
    const until = new Date();
    until.setFullYear(until.getFullYear() + 1);
    const since = appointmentsFetchedSince.value || new Date();

    await Promise.all([
      store.dispatch('calendarioOpenDays/get', { professionalId }),
      store.dispatch('calendarioAppointments/getRange', {
        since: since.toISOString(),
        until: until.toISOString(),
        professionalId,
      }),
      store.dispatch('calendarioWaitlistEntries/get', { professionalId }),
    ]);
  } finally {
    isSoftRefreshing.value = false;
  }
};

// Mismo patron de setInterval en onMounted + clearInterval en onUnmounted
// que ya usan CalendarioAgendaPage/CalendarioDayGrid para la linea de
// "ahora" -- pedido explicito del usuario: esta pestana queda fija todo el
// dia mientras cambia estados desde OTRA pestana (Conversaciones/Agenda de
// hoy), y necesita verlos sin tener que recargar a mano.
const AUTO_REFRESH_INTERVAL_MS = 2 * 60 * 1000;
let autoRefreshTimer = null;
onMounted(() => {
  autoRefreshTimer = setInterval(softRefresh, AUTO_REFRESH_INTERVAL_MS);
});
onUnmounted(() => {
  if (autoRefreshTimer) clearInterval(autoRefreshTimer);
});

const onTabChanged = tab => {
  activeProfessionalId.value = tab.id;
};

watch(activeProfessionalId, fetchForActiveProfessional);

const refresh = fetchForActiveProfessional;

const onOpenDayCreated = refresh;
const closeOpenAgendaPanel = () => {
  showOpenAgendaPanel.value = false;
};

// Crear/cancelar/cambiar el estado de una cita ya deja todo in-place en el
// store (addAppointment/editAppointment, ver calendarioAppointments.js) --
// antes estos 3 handlers llamaban refresh() completo (resetea paginacion +
// vuelve a pedir todo + fuerza scroll al fondo), que era precisamente la
// otra mitad del bug de "se me va hasta arriba". Lo unico que puede haber
// quedado desactualizado es la lista de espera (una cita nueva puede
// cumplir una entrada en espera; cancelar puede reactivar una).
const refreshWaitlistOnly = () => {
  if (!activeProfessionalId.value) return;
  store.dispatch('calendarioWaitlistEntries/get', {
    professionalId: activeProfessionalId.value,
  });
};

const setStatus = async (appointment, status) => {
  if (status === 'cancelled') {
    openCancelModal(appointment);
    return;
  }
  updatingAppointmentId.value = appointment.id;
  try {
    await store.dispatch('calendarioAppointments/update', {
      id: appointment.id,
      status,
    });
    useAlert(t('CALENDARIO.APPOINTMENTS.UPDATE_SUCCESS'));
  } catch (error) {
    useAlert(
      error?.response?.data?.error || t('CALENDARIO.APPOINTMENTS.UPDATE_ERROR')
    );
  } finally {
    updatingAppointmentId.value = null;
  }
};

const setAmountToCollect = async (appointment, amountToCollect) => {
  updatingAppointmentId.value = appointment.id;
  try {
    await store.dispatch('calendarioAppointments/update', {
      id: appointment.id,
      amount_to_collect: amountToCollect,
    });
    useAlert(t('CALENDARIO.APPOINTMENTS.UPDATE_SUCCESS'));
  } catch (error) {
    useAlert(
      error?.response?.data?.error || t('CALENDARIO.APPOINTMENTS.UPDATE_ERROR')
    );
  } finally {
    updatingAppointmentId.value = null;
  }
};

const bookFromWaitlist = entry => {
  resetPresets();
  presetContact.value = { id: entry.contact_id, name: entry.contact_name };
  presetServiceId.value = entry.service_id;
  presetProfessionalId.value = entry.professional_id;
  showWaitlistPanel.value = false;
  showFormModal.value = true;
};

// En modo expandido, "Agendar" arma la entrada en vez de abrir el modal
// completo -- el usuario elige el dia haciendo click en "Agendar aqui" de
// una tarjeta ya abierta. Fuera de ese modo, el comportamiento es el de
// siempre (abre el modal).
const onWaitlistBook = entry => {
  if (isExpanded.value) {
    armedEntry.value = entry;
    openQuickBookWindow.value = null;
  } else {
    bookFromWaitlist(entry);
  }
};

// La hora de apertura "oficial" de cada ventana -- el modal completo
// siempre usa 8:00 para cualquier ventana (simplificacion vieja, sin
// tocar); el popover nuevo si distingue tarde de manana/todo el dia.
const defaultTimeForWindow = timeWindow =>
  timeWindow === 'afternoon' ? '14:00' : '08:00';

const onQuickBooked = async () => {
  cancelArming();
  await refresh();
  await inlineWaitlistRef.value?.fetchEntries();
};

onMounted(async () => {
  try {
    await Promise.all([
      store.dispatch('calendarioProfessionals/get'),
      store.dispatch('calendarioServices/get'),
      store.dispatch('calendarioPayers/get'),
      store.dispatch('calendarioSpecialties/get'),
    ]);
    if (filteredProfessionals.value.length) {
      activeProfessionalId.value = filteredProfessionals.value[0].id;
    }
  } catch (error) {
    useAlert(t('CALENDARIO.SCHEDULES.FETCH_ERROR'));
  }
});
</script>

<template>
  <div class="h-full flex flex-col gap-4 min-h-0">
    <template v-if="!isExpanded">
      <div class="flex items-center justify-end flex-wrap gap-2">
        <div class="flex items-center gap-2">
          <!-- Burbuja con el total de esta profesional -- pedido explicito
          del usuario: poder ver de un vistazo cuantos hay esperando sin
          tener que abrir el panel. relative/absolute porque Button no
          tiene un slot de badge propio. -->
          <div class="relative">
            <Button
              faded
              slate
              size="sm"
              :label="t('CALENDARIO.WAITLIST.OPEN_BUTTON')"
              @click="showWaitlistPanel = true"
            />
            <span
              v-if="pendingWaitlistCount"
              class="absolute -top-1.5 -right-1.5 flex items-center justify-center min-w-[18px] h-[18px] px-1 rounded-full bg-n-ruby-9 text-white text-[10px] font-medium leading-none"
            >
              {{ pendingWaitlistCount }}
            </span>
          </div>
          <Button
            faded
            slate
            size="sm"
            :label="t('CALENDARIO.SCHEDULES.EXPAND_BUTTON')"
            @click="isExpanded = true"
          />
        </div>
      </div>

      <div class="flex flex-col gap-1 w-fit">
        <label class="text-xs text-n-slate-11">{{
          t('CALENDARIO.SCHEDULES.FILTERS.SPECIALTY_LABEL')
        }}</label>
        <Select
          v-model="selectedSpecialtyId"
          :options="specialtyFilterOptions"
        />
      </div>

      <TabBar
        v-if="tabs.length"
        :tabs="tabs"
        :initial-active-tab="activeTabIndex"
        @tab-changed="onTabChanged"
      />

      <div class="flex flex-wrap items-end gap-3">
        <div class="flex flex-col gap-1">
          <label class="text-xs text-n-slate-11">{{
            t('CALENDARIO.SCHEDULES.FILTERS.SERVICE_LABEL')
          }}</label>
          <Select v-model="selectedServiceId" :options="serviceFilterOptions" />
        </div>
        <div class="flex flex-col gap-1">
          <label class="text-xs text-n-slate-11">{{
            t('CALENDARIO.SCHEDULES.FILTERS.PAYER_LABEL')
          }}</label>
          <MultiSelect v-model="selectedPayers" :options="payerFilterOptions" />
        </div>
      </div>
    </template>

    <!-- Expandida, esto se teletransporta fuera de todo el layout normal
    (sidebar de Chatwoot, pestanas de Calendario, filtros de esta pagina) a
    un overlay de pantalla completa -- pedido explicito del usuario: "ya no
    me interesa ni el panel lateral, ni el boton de agenda por profesional,
    ni especialidad, ni servicio, ni estadisticas... literalmente solo
    quiero ver la agenda de los dias en un lado y en el otro la lista de
    espera". No existe ya un mecanismo en este codebase para ocultar el
    sidebar global, y agregar uno (estado compartido leido por
    Dashboard.vue) hubiera sido mucho mas invasivo que simplemente teletransportar
    este bloque a <body> con un z-index alto. -->
    <Teleport to="body" :disabled="!isExpanded">
      <div
        :class="
          isExpanded
            ? 'fixed inset-0 z-[100] bg-n-surface-1 p-4 flex flex-col gap-3'
            : 'flex-1 min-h-0 flex flex-col gap-3'
        "
      >
        <div v-if="isExpanded" class="flex items-center justify-between gap-2">
          <TabBar
            v-if="tabs.length"
            :tabs="tabs"
            :initial-active-tab="activeTabIndex"
            @tab-changed="onTabChanged"
          />
          <span v-else class="text-sm font-medium text-n-slate-12">
            {{ activeProfessionalName }}
          </span>
          <div class="flex items-center gap-2">
            <!-- Boton de refresco manual -- pedido explicito del usuario:
            "un botón al lado de Colapsad[o], como un círculo de carga".
            Icono gira mientras isSoftRefreshing para dar feedback de que
            si esta pasando algo (sin esto, un refresco sin cambios visibles
            se ve igual que un click que no hizo nada). -->
            <button
              type="button"
              class="i-lucide-refresh-cw size-4 text-n-slate-11 hover:text-n-slate-12"
              :class="isSoftRefreshing ? 'animate-spin' : ''"
              :disabled="isSoftRefreshing"
              @click="softRefresh"
            />
            <Button
              faded
              slate
              size="sm"
              :label="t('CALENDARIO.SCHEDULES.COLLAPSE_BUTTON')"
              @click="isExpanded = false"
            />
          </div>
        </div>

        <div
          v-if="isInitialLoading"
          class="flex items-center justify-center py-8"
        >
          <Spinner />
        </div>
        <!-- flex-1 + min-h-0: esta seccion absorbe TODO el alto restante de la
        pantalla (sin scroll de pagina, pedido explicito) -- adentro, solo la
        tarjeta de dias (tambien flex-1 min-h-0) se encoge/expande y hace scroll
        por su cuenta; el boton de abrir agenda y su panel quedan con su alto
        natural, siempre visibles debajo. Expandida, la lista de espera vive al
        lado como segunda columna de esta misma fila, en vez de como drawer. -->
        <div v-else class="flex-1 min-h-0 flex flex-row gap-3">
          <!-- Si hay alguien armado, el banner queda fijo arriba de los dias --
      explica que esta pasando y permite cancelar sin tener que buscar la
      entrada de nuevo en la lista de espera. -->
          <div class="flex-1 min-h-0 flex flex-col gap-3">
            <div
              v-if="armedEntry"
              class="flex items-center justify-between gap-2 rounded-lg bg-n-amber-3 text-n-amber-11 px-3 py-2"
            >
              <span class="text-sm">
                {{
                  t('CALENDARIO.WAITLIST.QUICK_BOOK.ARMED_BANNER', {
                    name: armedEntry.contact_name,
                  })
                }}
              </span>
              <Button
                faded
                slate
                size="sm"
                :label="t('CALENDARIO.WAITLIST.QUICK_BOOK.CANCEL')"
                @click="cancelArming"
              />
            </div>
            <!-- Una sola tarjeta envuelve todos los dias -- el scroll (y el
        "cargar mas" de arriba) ocurre adentro de este contenedor, no de la
        pagina completa, para que el resto de la pantalla (profesionales,
        asistencia, CSV) quede siempre visible mientras se revisan fechas. -->
            <div
              class="flex-1 min-h-0 flex flex-col border border-n-slate-5 overflow-y-auto"
              :class="contentReady ? 'visible' : 'invisible'"
            >
              <div
                v-if="!openDays.length"
                class="flex flex-col items-center gap-2 text-center py-8"
              >
                <p class="text-sm text-n-slate-10">
                  {{ t('CALENDARIO.SCHEDULES.EMPTY') }}
                </p>
                <p v-if="pendingWaitlistCount" class="text-sm text-n-slate-11">
                  {{
                    t('CALENDARIO.SCHEDULES.EMPTY_WITH_WAITLIST', {
                      count: pendingWaitlistCount,
                    })
                  }}
                </p>
                <Button
                  v-if="pendingWaitlistCount"
                  faded
                  slate
                  size="sm"
                  :label="t('CALENDARIO.WAITLIST.OPEN_BUTTON')"
                  @click="showWaitlistPanel = true"
                />
              </div>

              <template v-else>
                <div
                  :class="[
                    GRID_COLUMNS_CLASS,
                    GRID_FONT_CLASS,
                    GRID_HEADER_ROW_CLASS,
                  ]"
                >
                  <span :class="GRID_HEADER_CELL_CLASS">{{
                    t('CALENDARIO.APPOINTMENTS.TABLE.HOUR')
                  }}</span>
                  <span :class="GRID_HEADER_CELL_CLASS">{{
                    t('CALENDARIO.APPOINTMENTS.TABLE.CONTACT')
                  }}</span>
                  <span :class="GRID_HEADER_CELL_CLASS">{{
                    t('CALENDARIO.APPOINTMENTS.TABLE.DOCUMENT')
                  }}</span>
                  <span :class="GRID_HEADER_CELL_CLASS">{{
                    t('CALENDARIO.APPOINTMENTS.TABLE.PHONE')
                  }}</span>
                  <span :class="GRID_HEADER_CELL_CLASS">{{
                    t('CALENDARIO.APPOINTMENTS.TABLE.SERVICE')
                  }}</span>
                  <span :class="GRID_HEADER_CELL_CLASS">{{
                    t('CALENDARIO.APPOINTMENTS.TABLE.PAYER')
                  }}</span>
                  <span :class="GRID_HEADER_CELL_CLASS" class="justify-end">{{
                    t('CALENDARIO.APPOINTMENTS.TABLE.AMOUNT_TO_COLLECT')
                  }}</span>
                  <span :class="GRID_HEADER_CELL_CLASS" />
                  <span :class="GRID_HEADER_CELL_CLASS">{{
                    t('CALENDARIO.APPOINTMENTS.TABLE.STATUS')
                  }}</span>
                  <span
                    class="flex items-center justify-center h-full px-1 border-r border-n-slate-5 truncate [grid-column:span_3]"
                    >{{ t('CALENDARIO.APPOINTMENTS.TABLE.ACTIONS') }}</span
                  >
                </div>

                <!-- Arriba de la lista: aqui vive "cargar mas" porque la lista
        va antiguo-arriba/reciente-abajo (igual que el Excel) -- extender
        hacia el pasado agrega tarjetas arriba, no abajo. -->
                <div v-if="hasMoreOpenDays" class="flex justify-center py-2">
                  <Button
                    faded
                    slate
                    size="sm"
                    :label="t('CALENDARIO.SCHEDULES.LOAD_MORE')"
                    @click="loadMore"
                  />
                </div>

                <template
                  v-for="(group, groupIndex) in visibleDateGroups"
                  :key="group.date"
                >
                  <!-- Fila en blanco entre dias -- pedido explicito del
                  usuario: antes la ultima cita de un dia quedaba pegada al
                  encabezado del dia siguiente sin ninguna separacion
                  visual. No se pone antes del primer grupo. -->
                  <!-- shrink-0: sin esto, este div vacio (min-content de 0)
                  es el que absorbe TODO el encogimiento del flex-col
                  contenedor (overflow-y-auto) en vez de respetar los 24px
                  pedidos -- colapsaba a 0px en la practica. -->
                  <div
                    v-if="groupIndex > 0"
                    class="h-6 shrink-0 bg-n-background"
                  />

                  <div class="border-b border-n-slate-5">
                    <div
                      :class="[
                        GRID_FONT_CLASS,
                        isToday(group.date) ? 'bg-n-ruby-9' : 'bg-n-slate-4',
                      ]"
                      class="flex items-baseline gap-2 flex-wrap border-b border-n-slate-5 px-1.5 py-1"
                    >
                      <span
                        class="text-xs font-bold capitalize"
                        :class="
                          isToday(group.date) ? 'text-white' : 'text-n-slate-12'
                        "
                        >{{ formatOpenDayDate(group.date) }}</span
                      >
                      <span
                        v-if="group.dateNotes"
                        class="text-xs"
                        :class="
                          isToday(group.date) ? 'text-white' : 'text-n-slate-11'
                        "
                      >
                        {{ group.dateNotes }}
                      </span>
                    </div>

                    <div
                      v-for="(openDay, index) in group.openDaysForDate"
                      :key="openDay.id"
                      :class="index > 0 ? 'border-t border-n-slate-5' : ''"
                    >
                      <div
                        :class="[GRID_FONT_CLASS]"
                        class="flex items-center justify-between flex-wrap gap-2 px-1.5 py-0.5"
                      >
                        <span
                          class="text-[11px] font-semibold text-n-slate-11 uppercase tracking-wide"
                        >
                          {{ windowLabel(openDay.time_window) }}
                        </span>
                        <div class="flex items-center gap-2">
                          <button
                            v-if="armedEntry"
                            type="button"
                            class="rounded-none h-6 px-2 border border-n-blue-8 bg-n-brand text-white text-xs font-medium hover:brightness-110"
                            @click="openQuickBookWindow = openDay.id"
                          >
                            {{
                              t('CALENDARIO.SCHEDULES.BOOK_HERE_BUTTON', {
                                name: armedEntry.contact_name,
                              })
                            }}
                          </button>
                          <button
                            type="button"
                            class="rounded-none flex items-center gap-1 h-6 px-2 border border-n-slate-5 bg-n-slate-1 text-n-slate-12 text-xs font-medium hover:bg-n-slate-3"
                            @click="openCreateForOpenDay(openDay)"
                          >
                            <span class="i-lucide-plus size-3" />
                            {{
                              t('CALENDARIO.SCHEDULES.ADD_APPOINTMENT_BUTTON')
                            }}
                          </button>
                        </div>
                      </div>

                      <WaitlistQuickBookPopover
                        v-if="armedEntry && openQuickBookWindow === openDay.id"
                        :armed-entry="armedEntry"
                        :target-professional-id="openDay.professional_id"
                        :date="openDay.date"
                        :default-time="
                          defaultTimeForWindow(openDay.time_window)
                        "
                        @cancel="openQuickBookWindow = null"
                        @booked="onQuickBooked"
                      />

                      <div v-if="appointmentsForOpenDay(openDay).length">
                        <!-- La sub-etiqueta Mañana/Tarde por franja solo tiene
                      sentido cuando el profesional abrio UN SOLO OpenDay
                      "todo el dia" y adentro hay que distinguir cuales citas
                      son de manana y cuales de tarde -- si el OpenDay YA es
                      "Mañana" o "Tarde" (el caso normal, ver windowLabel de
                      arriba), repetir la misma etiqueta aqui abajo era un
                      bug reportado por el usuario ("Mañana" aparecia dos
                      veces seguidas). -->
                        <template
                          v-for="period in ['morning', 'afternoon']"
                          :key="period"
                        >
                          <div v-if="splitByTimeOfDay(openDay)[period].length">
                            <span
                              v-if="openDay.time_window === 'full_day'"
                              :class="[GRID_FONT_CLASS]"
                              class="block text-[11px] font-medium text-n-slate-10 uppercase tracking-wide px-1.5 bg-n-slate-1 border-b border-n-slate-5"
                            >
                              {{ windowLabel(period) }}
                            </span>
                            <AppointmentRow
                              v-for="appointment in splitByTimeOfDay(openDay)[
                                period
                              ]"
                              :key="appointment.id"
                              :appointment="appointment"
                              :account-id="accountId"
                              :updating="
                                updatingAppointmentId === appointment.id
                              "
                              @open-detail="openDetailModal"
                              @open-conversation="openConversation"
                              @set-status="setStatus"
                              @set-amount-to-collect="setAmountToCollect"
                              @reschedule="openRescheduleModal"
                              @quick-book-after="openQuickBookAfter"
                              @delete="openDeleteModal"
                            />
                          </div>
                        </template>
                      </div>
                      <p
                        v-else
                        class="text-xs text-n-slate-10 italic px-1.5 py-1"
                      >
                        {{
                          isHiddenByFilters(openDay)
                            ? t('CALENDARIO.SCHEDULES.HIDDEN_BY_FILTERS')
                            : t('CALENDARIO.SCHEDULES.EMPTY_OPEN_DAY')
                        }}
                      </p>
                    </div>
                  </div>
                </template>
              </template>

              <!-- Ancla invisible solo para el auto-scroll al fondo (ver
        fetchForActiveProfessional) -- el boton de abrir agenda ya no vive
        aqui adentro, pero el scroll-to-bottom si sigue necesitando un punto
        de referencia dentro del area con scroll. -->
              <div ref="bottomSentinel" class="h-px" />
            </div>

            <div class="flex justify-center">
              <Button
                faded
                slate
                size="sm"
                icon="i-lucide-calendar-plus"
                :label="t('CALENDARIO.SCHEDULES.OPEN_MULTIPLE.BUTTON')"
                :disabled="!activeProfessionalId"
                @click="showOpenAgendaPanel = true"
              />
            </div>
          </div>

          <WaitlistPanel
            v-if="isExpanded"
            ref="inlineWaitlistRef"
            inline
            show
            :professional-id="activeProfessionalId"
            :service-id="selectedServiceId"
            @update:service-id="selectedServiceId = $event"
            @book="onWaitlistBook"
          />
        </div>
      </div>
    </Teleport>

    <woot-modal v-model:show="showFormModal" :on-close="closeFormModal">
      <AppointmentFormModal
        :preset-contact="presetContact"
        :preset-service-id="presetServiceId"
        :preset-professional-id="presetProfessionalId"
        :preset-starts-at="presetStartsAt"
        @close="closeFormModal"
        @created="refreshWaitlistOnly"
      />
    </woot-modal>

    <woot-modal
      v-model:show="showRescheduleModal"
      :on-close="closeRescheduleModal"
    >
      <RescheduleAppointmentModal
        v-if="reschedulingAppointment"
        :appointment="reschedulingAppointment"
        @close="closeRescheduleModal"
      />
    </woot-modal>

    <woot-modal v-model:show="showCancelModal" :on-close="closeCancelModal">
      <CancelAppointmentModal
        v-if="cancellingAppointment"
        :appointment="cancellingAppointment"
        @close="closeCancelModal"
        @cancelled="refreshWaitlistOnly"
      />
    </woot-modal>

    <woot-delete-modal
      v-model:show="showDeleteModal"
      :on-close="closeDeleteModal"
      :on-confirm="confirmDelete"
      :title="t('CALENDARIO.APPOINTMENTS.DELETE_CONFIRM.TITLE')"
      :message="t('CALENDARIO.APPOINTMENTS.DELETE_CONFIRM.MESSAGE')"
      :confirm-text="t('CALENDARIO.APPOINTMENTS.DELETE_CONFIRM.CONFIRM')"
      :reject-text="t('CALENDARIO.APPOINTMENTS.DELETE_CONFIRM.CANCEL')"
    />

    <woot-modal v-model:show="showDetailModal" :on-close="closeDetailModal">
      <AppointmentDetailModal
        v-if="selectedAppointmentId"
        :appointment-id="selectedAppointmentId"
        @close="closeDetailModal"
        @reschedule="openRescheduleModal"
        @cancel="openCancelModal"
        @changed="refreshWaitlistOnly"
      />
    </woot-modal>

    <WaitlistPanel
      v-if="!isExpanded"
      :show="showWaitlistPanel"
      :professional-id="activeProfessionalId"
      @close="showWaitlistPanel = false"
      @book="onWaitlistBook"
    />

    <!-- Pantalla completa a proposito -- pedido explicito del usuario: "que
    sea un modal que me ocupe toda la pantalla, para que sea más fácil para
    la persona entender que acaba de abrir un día de agenda", en vez del
    panel pequeño inline de antes (aplica igual en modo expandido y no
    expandido, ver boton de arriba). -->
    <woot-modal
      v-model:show="showOpenAgendaPanel"
      :on-close="closeOpenAgendaPanel"
      full-width
    >
      <OpenAgendaPanel
        v-if="activeProfessionalId"
        :professional-id="activeProfessionalId"
        @close="closeOpenAgendaPanel"
        @created="onOpenDayCreated"
      />
    </woot-modal>
  </div>
</template>
