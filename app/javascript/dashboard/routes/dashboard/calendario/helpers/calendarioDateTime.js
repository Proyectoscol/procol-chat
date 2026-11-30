// El consultorio opera en Colombia -- toda fecha/hora de Calendario se
// muestra en es-CO y America/Bogota explicitos, sin importar en que zona
// horaria corra el navegador (el servidor local de pruebas puede estar en
// cualquier otra). Usar `undefined` como locale (como hacia el resto del
// codebase) deja que el idioma del sistema operativo decida -- por eso dias
// y meses aparecian en ingles en maquinas con el SO en ingles.
export const COLOMBIA_TIME_ZONE = 'America/Bogota';
const LOCALE = 'es-CO';

// OpenDay#date (y cualquier "YYYY-MM-DD" de un <input type="date">) es una
// fecha pura, sin hora real -- se ancla a mediodia UTC antes de formatear en
// America/Bogota (UTC-5 -> 7am) para que SIEMPRE caiga en el mismo dia
// calendario, sin el bug ya conocido de interpretar "YYYY-MM-DD" como
// medianoche UTC (que en Bogota cae en el dia anterior).
const anchorDateOnly = dateString => {
  const [y, m, d] = dateString.split('-').map(Number);
  return new Date(Date.UTC(y, m - 1, d, 12));
};

export const formatDateOnlyEs = (dateString, options = {}) =>
  anchorDateOnly(dateString).toLocaleDateString(LOCALE, {
    timeZone: COLOMBIA_TIME_ZONE,
    ...options,
  });

export const formatInstantDateEs = (isoString, options = {}) =>
  new Date(isoString).toLocaleDateString(LOCALE, {
    timeZone: COLOMBIA_TIME_ZONE,
    ...options,
  });

// 24h (sin a. m./p. m.) a proposito -- pedido explicito del usuario: ancho
// fijo tipo Excel en las tablas de citas, y "a. m."/"p. m." hace que la
// columna de hora varie de ancho (o se parta en dos lineas) segun el caso.
export const formatInstantTimeEs = isoString =>
  new Date(isoString).toLocaleTimeString(LOCALE, {
    timeZone: COLOMBIA_TIME_ZONE,
    hour: '2-digit',
    minute: '2-digit',
    hour12: false,
  });

export const formatInstantDateTimeEs = isoString =>
  new Date(isoString).toLocaleString(LOCALE, {
    timeZone: COLOMBIA_TIME_ZONE,
    dateStyle: 'medium',
    timeStyle: 'short',
  });

// Hora local (0-23) de un instante ISO, expresada en hora de Bogota -- para
// decidir si un Appointment#starts_at cae en la ventana "morning" o
// "afternoon" de un OpenDay (ver AFTERNOON_START_HOUR en
// CalendarioSchedulesPage.vue). new Date(iso).getHours() usaria la zona del
// navegador/servidor en vez de Bogota, el mismo bug que dateKeyInColombia ya
// evita para la fecha.
export const hourInColombia = isoString => {
  const hour = Number(
    new Intl.DateTimeFormat('en-US', {
      timeZone: COLOMBIA_TIME_ZONE,
      hour: 'numeric',
      hour12: false,
    }).format(new Date(isoString))
  );
  // Algunos motores devuelven "24" para medianoche con hour12:false en vez
  // de "0" -- normalizar para que las comparaciones numericas de abajo no
  // se rompan en ese caso limite.
  return hour === 24 ? 0 : hour;
};

// Suma/resta dias de calendario a un "YYYY-MM-DD" (sin hora, sin zona) --
// para la navegacion dia-a-dia de Agenda de hoy (CalendarioAgendaPage). Usa
// el mismo anclaje a mediodia UTC que anchorDateOnly para que sumar/restar
// dias en UTC nunca cruce al dia calendario equivocado al formatear de
// vuelta, y lee los componentes con getUTC* (no locale-dependientes) para
// reconstruir el string.
export const shiftDateKey = (dateKey, deltaDays) => {
  const anchored = anchorDateOnly(dateKey);
  anchored.setUTCDate(anchored.getUTCDate() + deltaDays);
  const y = anchored.getUTCFullYear();
  const m = String(anchored.getUTCMonth() + 1).padStart(2, '0');
  const d = String(anchored.getUTCDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
};

// "YYYY-MM-DD" de un instante ISO, expresado en hora de Bogota -- para
// comparar un Appointment#starts_at contra un OpenDay#date (ya un string
// "YYYY-MM-DD" literal).
export const dateKeyInColombia = isoString => {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: COLOMBIA_TIME_ZONE,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).formatToParts(new Date(isoString));
  const lookup = Object.fromEntries(parts.map(p => [p.type, p.value]));
  return `${lookup.year}-${lookup.month}-${lookup.day}`;
};
