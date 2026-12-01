<script setup>
import { ref, computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useStore, useMapGetter } from 'dashboard/composables/store';
import Button from 'dashboard/components-next/button/Button.vue';
import TextArea from 'dashboard/components-next/textarea/TextArea.vue';
import DatePicker from 'vue-datepicker-next';
import { ES_DATEPICKER_LANG } from '../helpers/datepickerLang';

const props = defineProps({
  professionalId: { type: [Number, String], required: true },
});
const emit = defineEmits(['close', 'created']);

const { t } = useI18n();
const store = useStore();

const PAYER_KINDS = [
  'particular',
  'eps',
  'plan_complementario',
  'prepagada',
  'poliza',
];

const allServices = useMapGetter('calendarioServices/getServices');
// Solo los servicios que este profesional de verdad presta -- mismo join
// (Calendario::ServiceProfessional) que ya filtra el resto del modulo, para
// no ofrecer "habilitar" un servicio que el profesional ni siquiera tiene
// asignado.
const professionalServices = computed(() =>
  allServices.value.filter(service =>
    (service.professional_ids || []).includes(Number(props.professionalId))
  )
);

// "YYYY-MM-DD" en hora local -- nunca toISOString(), que correria la fecha
// un dia para cualquier zona negativa (America/Bogota es UTC-5). Mismo bug ya
// corregido en AppointmentFormContent/CancelAppointment para starts_at.
const pad = n => String(n).padStart(2, '0');
const formatDateInput = date =>
  `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`;

// Antes pedia un RANGO (fecha inicio + fecha fin) aunque el 95% de las veces
// se usa para un solo dia -- pedido explicito del usuario: "no me interesa
// que yo tenga que darle dos veces click... debería solamente pedirme una
// vez click en el calendario". Una sola fecha (no Date|null) en vez de
// [from, to]; matchingDates de abajo sigue funcionando igual (un rango de
// un solo dia), asi que el submit/la logica de creacion no cambia.
const selectedDate = ref(new Date());
// Sin default a proposito -- la asistente tiene que elegir la franja, un
// clic apurado no debe abrir "manana" por omision.
const timeWindow = ref('');
const notes = ref('');
// Vacios = acepta todos los servicios/tipos de pagador del profesional --
// mismo convenio "vacio = todos" que Calendario::AppointmentEventTrigger.
const startTime = ref('');
const serviceIds = ref([]);
const payerKinds = ref([]);
const isSubmitting = ref(false);

const payerKindOptions = computed(() =>
  PAYER_KINDS.map(kind => ({
    value: kind,
    label: t(`CALENDARIO.PAYERS.KIND_VALUES.${kind.toUpperCase()}`),
  }))
);

const toggleInArray = (arrayRef, value) => {
  const index = arrayRef.value.indexOf(value);
  if (index === -1) {
    arrayRef.value = [...arrayRef.value, value];
  } else {
    arrayRef.value = arrayRef.value.filter(item => item !== value);
  }
};
const toggleService = id => toggleInArray(serviceIds, id);
const togglePayerKind = kind => toggleInArray(payerKinds, kind);

const timeWindowOptions = [
  {
    value: 'morning',
    label: 'CALENDARIO.SCHEDULES.OPEN_MULTIPLE.WINDOW_MORNING',
  },
  {
    value: 'afternoon',
    label: 'CALENDARIO.SCHEDULES.OPEN_MULTIPLE.WINDOW_AFTERNOON',
  },
  {
    value: 'full_day',
    label: 'CALENDARIO.SCHEDULES.OPEN_MULTIPLE.WINDOW_FULL_DAY',
  },
];

// Sigue llamandose "matchingDates" (array) aunque ahora siempre tiene como
// mucho un elemento -- asi el submit de abajo no cambia nada.
const matchingDates = computed(() =>
  selectedDate.value ? [formatDateInput(selectedDate.value)] : []
);

const isFormInvalid = computed(
  () => !matchingDates.value.length || !timeWindow.value
);

const onClose = () => emit('close');

const submit = async () => {
  if (isSubmitting.value) return;
  isSubmitting.value = true;
  let opened = 0;
  let skipped = 0;
  // Secuencial (no Promise.all): el volumen de un consultorio es bajo y esto
  // evita saturar al servidor con decenas de POST simultaneos.
  // eslint-disable-next-line no-restricted-syntax
  for (const date of matchingDates.value) {
    try {
      // eslint-disable-next-line no-await-in-loop
      await store.dispatch('calendarioOpenDays/create', {
        professional_id: props.professionalId,
        date,
        time_window: timeWindow.value,
        notes: notes.value || null,
        start_time: startTime.value || null,
        service_ids: serviceIds.value,
        payer_kinds: payerKinds.value,
      });
      opened += 1;
    } catch (error) {
      if (error?.response?.status === 409) {
        skipped += 1;
      }
    }
  }
  isSubmitting.value = false;
  useAlert(
    t('CALENDARIO.SCHEDULES.OPEN_MULTIPLE.SUMMARY', { opened, skipped })
  );
  emit('created');
  onClose();
};
</script>

<template>
  <div
    class="flex flex-col gap-6 items-center justify-center w-full h-full p-6"
  >
    <h2 class="text-lg font-semibold text-n-slate-12">
      {{ t('CALENDARIO.SCHEDULES.OPEN_MULTIPLE.TITLE') }}
    </h2>

    <div class="flex flex-col gap-6 w-full max-w-sm">
      <div class="flex flex-col gap-1">
        <span
          class="text-xs font-medium text-n-slate-11 uppercase tracking-wide"
        >
          {{ t('CALENDARIO.SCHEDULES.OPEN_MULTIPLE.STEP_1') }}
        </span>
        <label class="text-sm text-n-slate-12">{{
          t('CALENDARIO.SCHEDULES.OPEN_MULTIPLE.DATE_LABEL')
        }}</label>
        <DatePicker
          v-model:value="selectedDate"
          type="date"
          :lang="ES_DATEPICKER_LANG"
          format="DD/MM/YYYY"
          input-class="w-full rounded-lg border border-n-weak bg-transparent px-3 py-2 text-sm"
        />
      </div>

      <div class="flex flex-col gap-1">
        <span
          class="text-xs font-medium text-n-slate-11 uppercase tracking-wide"
        >
          {{ t('CALENDARIO.SCHEDULES.OPEN_MULTIPLE.STEP_2') }}
        </span>
        <label class="text-sm text-n-slate-12">{{
          t('CALENDARIO.SCHEDULES.OPEN_MULTIPLE.WINDOW_LABEL')
        }}</label>
        <div class="flex gap-1">
          <button
            v-for="option in timeWindowOptions"
            :key="option.value"
            type="button"
            class="flex-1 px-2.5 py-2 text-sm rounded-lg border"
            :class="
              timeWindow === option.value
                ? 'bg-n-blue-9 text-white border-n-blue-9'
                : 'border-n-weak text-n-slate-11'
            "
            @click="timeWindow = option.value"
          >
            {{ t(option.label) }}
          </button>
        </div>
      </div>

      <div class="flex flex-col gap-1">
        <label class="text-sm text-n-slate-12">{{
          t('CALENDARIO.SCHEDULES.OPEN_MULTIPLE.START_TIME_LABEL')
        }}</label>
        <input
          v-model="startTime"
          type="time"
          class="w-full rounded-lg border border-n-weak bg-transparent px-3 py-2 text-sm"
        />
      </div>

      <div v-if="professionalServices.length" class="flex flex-col gap-1">
        <label class="text-sm text-n-slate-12">{{
          t('CALENDARIO.SCHEDULES.OPEN_MULTIPLE.SERVICE_LABEL')
        }}</label>
        <div
          class="grid grid-cols-2 gap-x-3 gap-y-1 p-2 border rounded-lg border-n-weak max-h-32 overflow-y-auto"
        >
          <div
            v-for="service in professionalServices"
            :key="service.id"
            class="flex items-center gap-2"
          >
            <input
              :id="`open-day-service-${service.id}`"
              type="checkbox"
              :checked="serviceIds.includes(service.id)"
              @change="toggleService(service.id)"
            />
            <label
              :for="`open-day-service-${service.id}`"
              class="text-sm text-n-slate-12"
            >
              {{ service.name }}
            </label>
          </div>
        </div>
        <p class="text-xs text-n-slate-10">
          {{ t('CALENDARIO.SCHEDULES.OPEN_MULTIPLE.SERVICE_HINT') }}
        </p>
      </div>

      <div class="flex flex-col gap-1">
        <label class="text-sm text-n-slate-12">{{
          t('CALENDARIO.SCHEDULES.OPEN_MULTIPLE.PAYER_KIND_LABEL')
        }}</label>
        <div
          class="grid grid-cols-2 gap-x-3 gap-y-1 p-2 border rounded-lg border-n-weak"
        >
          <div
            v-for="option in payerKindOptions"
            :key="option.value"
            class="flex items-center gap-2"
          >
            <input
              :id="`open-day-payer-kind-${option.value}`"
              type="checkbox"
              :checked="payerKinds.includes(option.value)"
              @change="togglePayerKind(option.value)"
            />
            <label
              :for="`open-day-payer-kind-${option.value}`"
              class="text-sm text-n-slate-12"
            >
              {{ option.label }}
            </label>
          </div>
        </div>
        <p class="text-xs text-n-slate-10">
          {{ t('CALENDARIO.SCHEDULES.OPEN_MULTIPLE.PAYER_KIND_HINT') }}
        </p>
      </div>

      <TextArea
        v-model="notes"
        :label="t('CALENDARIO.SCHEDULES.OPEN_MULTIPLE.NOTES_LABEL')"
        :max-length="500"
      />
    </div>

    <div class="flex items-center gap-2">
      <Button
        faded
        slate
        type="button"
        :label="t('CALENDARIO.APPOINTMENTS.FORM.CANCEL')"
        @click="onClose"
      />
      <Button
        :label="t('CALENDARIO.SCHEDULES.OPEN_MULTIPLE.SUBMIT')"
        :is-loading="isSubmitting"
        :disabled="isFormInvalid || isSubmitting"
        @click="submit"
      />
    </div>
  </div>
</template>
