<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { frontendURL } from 'dashboard/helper/URLHelper';
import {
  statusSelectOptions,
  statusRowBackgroundClass,
} from '../helpers/appointmentStatusActions';
import { formatInstantTimeEs } from '../helpers/calendarioDateTime';
import { documentTypeAbbreviation } from '../helpers/documentTypeAbbreviation';
import {
  GRID_COLUMNS_CLASS,
  GRID_FONT_CLASS,
} from '../helpers/excelGridStyles';

const props = defineProps({
  appointment: { type: Object, required: true },
  accountId: { type: [String, Number], required: true },
  updating: { type: Boolean, default: false },
});
const emit = defineEmits([
  'open-detail',
  'open-conversation',
  'set-status',
  'setAmountToCollect',
  'reschedule',
  'quick-book-after',
  'delete',
]);

const { t } = useI18n();

const statusOptions = computed(() => statusSelectOptions(t));

const statusLabel = computed(
  () =>
    statusOptions.value.find(
      option => option.value === props.appointment.status
    )?.label || ''
);

const contactUrl = computed(() =>
  frontendURL(
    `accounts/${props.accountId}/contacts/${props.appointment.contact_id}`
  )
);

const documentLabel = computed(() => {
  if (!props.appointment.contact_identifier) return '';
  return `${documentTypeAbbreviation(props.appointment.contact_document_type)} ${props.appointment.contact_identifier}`;
});

// Un solo numero visible (ahorra ancho, pedido explicito) -- si hay
// secundario, el tooltip al pasar el mouse muestra ambos.
const phoneTooltip = computed(() => {
  if (!props.appointment.contact_secondary_phone_number) return null;
  return `${props.appointment.contact_phone_number} / ${props.appointment.contact_secondary_phone_number}`;
});

// Reagendar una cita ya atendida no tiene sentido -- pedido explicito del
// usuario, aplica a ambas tablas (Agenda de hoy y Agendas) porque comparten
// este mismo componente de fila.
const canReschedule = computed(() => props.appointment.status !== 'attended');

// Pedido explicito del usuario: la columna de hora debe mostrar el rango
// completo de la cita ("09:00-09:15"), no solo la hora de inicio -- antes
// no se veia cuando terminaba una cita sin abrir el detalle.
const timeRangeLabel = computed(
  () =>
    `${formatInstantTimeEs(props.appointment.starts_at)}-${formatInstantTimeEs(props.appointment.ends_at)}`
);

// amount_to_collect es control interno (lo que de verdad hay que cobrar en
// la cita), distinto de appointment.price (precio de catalogo calculado por
// servicio/pagador) -- edicion inline directa desde la grilla, pedido
// explicito del usuario.
const amountToCollectInput = ref(props.appointment.amount_to_collect ?? '');
watch(
  () => props.appointment.amount_to_collect,
  value => {
    amountToCollectInput.value = value ?? '';
  }
);

const commitAmountToCollect = event => {
  const raw = event.target.value;
  const parsed = raw === '' ? null : Number(raw);
  if (parsed === (props.appointment.amount_to_collect ?? null)) return;
  emit('setAmountToCollect', props.appointment, parsed);
};
</script>

<template>
  <div
    :class="[
      GRID_COLUMNS_CLASS,
      GRID_FONT_CLASS,
      statusRowBackgroundClass(appointment.status),
    ]"
    class="grid items-stretch h-6 cursor-pointer border-b border-n-slate-5 text-xs text-n-slate-12 hover:bg-n-slate-2"
    @click="emit('open-detail', appointment)"
  >
    <span
      :title="timeRangeLabel"
      class="flex items-center h-full px-1.5 border-r border-n-slate-5 tabular-nums truncate"
    >
      {{ timeRangeLabel }}
    </span>

    <router-link
      :to="contactUrl"
      :title="appointment.contact_name"
      class="flex items-center h-full px-1.5 border-r border-n-slate-5 font-medium hover:underline truncate"
      @click.stop
    >
      {{ appointment.contact_name }}
    </router-link>

    <span
      :title="documentLabel"
      class="flex items-center h-full px-1.5 border-r border-n-slate-5 truncate"
    >
      {{ documentLabel }}
    </span>

    <a
      v-if="appointment.contact_phone_number"
      v-tooltip.top="phoneTooltip"
      :href="`tel:${appointment.contact_phone_number}`"
      class="flex items-center h-full px-1.5 border-r border-n-slate-5 hover:text-n-teal-9 hover:underline truncate"
      @click.stop
    >
      {{ appointment.contact_phone_number }}
    </a>
    <span v-else class="border-r border-n-slate-5" />

    <span
      :title="appointment.service_name"
      class="flex items-center h-full px-1.5 border-r border-n-slate-5 truncate"
    >
      {{ appointment.service_name }}
    </span>

    <span
      :title="appointment.payer_name"
      class="flex items-center h-full px-1.5 border-r border-n-slate-5 truncate"
    >
      {{ appointment.payer_name }}
    </span>

    <span
      class="flex items-center h-full px-1 border-r border-n-slate-5 overflow-hidden"
    >
      <!-- Dos bugs reales reportados por el usuario con capturas de
      pantalla en produccion: (1) el cromo nativo del input numerico sin
      resetear se veia como una pastilla gris (appearance-none + quitar
      spin buttons + border/padding en 0, ya corregido). (2) ese input,
      SIN overflow-hidden en su <span> contenedor (a diferencia de todas
      las demas celdas de esta fila), se desbordaba fuera de la fila fija
      de 24px (h-6 en el div raiz) y quedaba flotando visualmente entre
      dos filas -- leading-none fuerza su caja de texto a no exceder la
      altura de la celda, y overflow-hidden en el <span> recorta cualquier
      resto si aun asi se pasara. -->
      <input
        v-model="amountToCollectInput"
        type="number"
        min="0"
        step="1000"
        :disabled="updating"
        placeholder="—"
        class="w-full h-full m-0 border-0 rounded-none bg-transparent p-0 text-right leading-none tabular-nums outline-none appearance-none [&::-webkit-outer-spin-button]:appearance-none [&::-webkit-inner-spin-button]:appearance-none [-moz-appearance:textfield] disabled:cursor-default placeholder:text-n-slate-8"
        @click.stop
        @change="commitAmountToCollect"
      />
    </span>

    <span
      class="flex items-center justify-center h-full border-r border-n-slate-5"
    >
      <button
        v-if="appointment.conversation_id"
        type="button"
        class="i-lucide-message-circle size-3 text-n-slate-10 hover:text-n-blue-text shrink-0"
        @click.stop="emit('open-conversation', appointment)"
      />
    </span>

    <span
      class="relative flex items-center h-full px-1.5 border-r border-n-slate-5 overflow-hidden"
    >
      <!-- El <select> nativo renderiza el texto borroso a esta altura/tamano
      (confirmado: el texto visible de un <select> comprimido a 24px sufre un
      escalado interno de Chromium que no pasa con texto normal) -- pedido
      explicito del usuario: "no se lee". Se muestra el valor como texto
      plano normal (siempre nitido) y el <select> real queda invisible
      encima, ocupando toda la celda, para seguir abriendo las opciones
      nativas al hacer clic. -->
      <span class="flex-1 truncate pointer-events-none">{{ statusLabel }}</span>
      <span
        class="i-lucide-chevron-down size-3 text-n-slate-10 shrink-0 pointer-events-none"
      />
      <select
        :value="appointment.status"
        :disabled="updating"
        class="absolute inset-0 w-full h-full opacity-0 cursor-pointer disabled:cursor-default"
        @click.stop
        @change="emit('set-status', appointment, $event.target.value)"
      >
        <option
          v-for="option in statusOptions"
          :key="option.value"
          :value="option.value"
        >
          {{ option.label }}
        </option>
      </select>
    </span>

    <span
      class="flex items-center justify-center h-full border-r border-n-slate-5"
    >
      <button
        v-if="canReschedule"
        v-tooltip.top="t('CALENDARIO.APPOINTMENTS.ACTIONS.RESCHEDULE')"
        type="button"
        class="i-lucide-calendar-clock size-3 text-n-slate-10 hover:text-n-blue-text shrink-0"
        @click.stop="emit('reschedule', appointment)"
      />
    </span>

    <span
      class="flex items-center justify-center h-full border-r border-n-slate-5"
    >
      <button
        v-tooltip.top="t('CALENDARIO.APPOINTMENTS.QUICK_BOOK_AFTER_TOOLTIP')"
        type="button"
        class="i-lucide-calendar-plus size-3 text-n-slate-10 hover:text-n-blue-text shrink-0"
        @click.stop="emit('quick-book-after', appointment)"
      />
    </span>

    <span class="flex items-center justify-center h-full">
      <button
        v-tooltip.top="t('CALENDARIO.APPOINTMENTS.DELETE_BUTTON')"
        type="button"
        class="i-lucide-trash-2 size-3 text-n-slate-10 hover:text-n-ruby-9 shrink-0"
        @click.stop="emit('delete', appointment)"
      />
    </span>
  </div>
</template>
