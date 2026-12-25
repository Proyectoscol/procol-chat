<script setup>
import { ref, computed, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { format, startOfYear } from 'date-fns';
import WootDatePicker from 'dashboard/components/ui/DatePicker/DatePicker.vue';
import { DATE_RANGE_TYPES } from 'dashboard/components/ui/DatePicker/helpers/DatePickerHelper';
import MultiSelect from 'dashboard/components-next/filter/inputs/MultiSelect.vue';
import SingleSelect from 'dashboard/components-next/filter/inputs/SingleSelect.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Icon from 'dashboard/components-next/icon/Icon.vue';

const props = defineProps({
  filterOptions: { type: Object, default: () => ({}) },
  // "Salesforce en vivo" no se puede filtrar por rango de fechas: son
  // totales ya precalculados por Salesforce al momento de la corrida, no
  // filas que se puedan re-cortar a un sub-rango después (ver MAZDA_REPORT.LIVE.DATE_NOTE).
  hideDateRange: { type: Boolean, default: false },
  // Filtros que el agente tiene fijados y no puede cambiar, p.ej.
  // { city: ['Manizales'] } para el gerente de esa sede. El servidor los
  // fuerza igualmente; aquí solo se muestran para que se entienda por qué
  // los datos están recortados.
  lockedScope: { type: Object, default: () => ({}) },
});

const emit = defineEmits(['change']);

const { t } = useI18n();

// Default año-a-la-fecha (1-enero del año actual -> hoy), igual que el
// programa de escritorio colautos-mazda-sync — los datos reales (Pedidos/
// Facturas/Oportunidades) llegan distribuidos a lo largo de todo el año,
// no solo en el mes en curso, y el default anterior (mes a la fecha) dejaba
// paneles enteros (ej. Facturación al público) vacíos la mayoría del año.
const customDateRange = ref([startOfYear(new Date()), new Date()]);
const selectedDateRange = ref(DATE_RANGE_TYPES.THIS_YEAR);
const selectedCompare = ref(null);

const COMPARE_OPTIONS = [
  {
    id: 'previous_period',
    name: t('MAZDA_REPORT.FILTERS.COMPARE_PREVIOUS'),
  },
  { id: 'previous_year', name: t('MAZDA_REPORT.FILTERS.COMPARE_YEAR') },
];

const FILTER_FIELDS = [
  { key: 'city', label: t('MAZDA_REPORT.FILTERS.CITY') },
  { key: 'advisor', label: t('MAZDA_REPORT.FILTERS.ADVISOR') },
  { key: 'line', label: t('MAZDA_REPORT.FILTERS.LINE') },
  { key: 'product', label: t('MAZDA_REPORT.FILTERS.PRODUCT') },
  { key: 'status', label: t('MAZDA_REPORT.ORDERS.STATUS') },
  {
    key: 'opportunity_type',
    label: t('MAZDA_REPORT.FILTERS.OPPORTUNITY_TYPE'),
  },
  { key: 'origin', label: t('MAZDA_REPORT.FILTERS.ORIGIN') },
  { key: 'stage', label: t('MAZDA_REPORT.FILTERS.STAGE') },
  { key: 'temperature', label: t('MAZDA_REPORT.FILTERS.TEMPERATURE') },
];

const selected = ref({
  city: [],
  advisor: [],
  line: [],
  product: [],
  status: [],
  opportunity_type: [],
  origin: [],
  stage: [],
  temperature: [],
});

// El backend ya devuelve "advisor" como [{ id, name }] (id = nombre
// normalizado, usado para filtrar); el resto de campos son arreglos planos.
const optionsFor = key => {
  const raw = props.filterOptions[key] || [];
  if (key === 'advisor') return raw;
  return raw.map(value => ({ id: value, name: value }));
};

// DatePicker.vue emite un array [start, end, rangeType], no un objeto.
const onDateRangeChange = ([startDate, endDate, rangeType]) => {
  customDateRange.value = [startDate, endDate];
  selectedDateRange.value = rangeType || DATE_RANGE_TYPES.CUSTOM_RANGE;
};

const payload = computed(() => ({
  // toISOString() convierte a UTC: un "fin de día" local (23:59:59.999,
  // como calcula "Mes anterior"/flechas de navegación) cruza al día
  // siguiente en UTC si la zona horaria está detrás de UTC (ej. Colombia,
  // UTC-5), mandando "2026-12-01" al backend en vez de "2026-11-30".
  // format() usa los componentes de hora local, sin ese corrimiento.
  since: customDateRange.value[0]
    ? format(customDateRange.value[0], 'yyyy-MM-dd')
    : undefined,
  until: customDateRange.value[1]
    ? format(customDateRange.value[1], 'yyyy-MM-dd')
    : undefined,
  compare: selectedCompare.value?.id || 'none',
  city: selected.value.city.map(o => o.id),
  advisor: selected.value.advisor.map(o => o.id),
  line: selected.value.line.map(o => o.id),
  product: selected.value.product.map(o => o.id),
  status: selected.value.status.map(o => o.id),
  opportunity_type: selected.value.opportunity_type.map(o => o.id),
  origin: selected.value.origin.map(o => o.id),
  stage: selected.value.stage.map(o => o.id),
  temperature: selected.value.temperature.map(o => o.id),
}));

watch(payload, value => emit('change', value), { immediate: true, deep: true });

// Colapsado (por defecto) solo se ven el rango de fechas y los filtros que
// ya tienen algo seleccionado; el resto quedan detrás de "Ver más filtros".
// Son 9 selects más fecha y comparación, y en la práctica casi siempre se
// usan uno o dos — mostrarlos todos llenaba dos filas de cabecera.
const showAllFilters = ref(false);

const isFieldActive = key => selected.value[key].length > 0;

const isFieldLocked = key => (props.lockedScope[key] || []).length > 0;

const lockedFields = computed(() =>
  FILTER_FIELDS.filter(field => isFieldLocked(field.key))
);

// Un campo fijado no se ofrece como select: se pinta aparte y no se puede
// tocar.
const visibleFields = computed(() =>
  (showAllFilters.value
    ? FILTER_FIELDS
    : FILTER_FIELDS.filter(field => isFieldActive(field.key))
  ).filter(field => !isFieldLocked(field.key))
);

// La comparación no es un campo de FILTER_FIELDS (es un select simple), pero
// sigue la misma regla: solo se ve si está puesta o si se desplegó todo.
const isCompareVisible = computed(
  () => showAllFilters.value || selectedCompare.value !== null
);

const hiddenFilterCount = computed(() => {
  const selectable = FILTER_FIELDS.length - lockedFields.value.length;
  const hiddenFields = selectable - visibleFields.value.length;
  return hiddenFields + (isCompareVisible.value ? 0 : 1);
});

const hasActiveFilters = computed(
  () =>
    selectedCompare.value !== null ||
    FILTER_FIELDS.some(field => isFieldActive(field.key))
);

// La navegación jerárquica del dashboard (clic en una ciudad o en un
// asesor) entra por aquí en vez de mantener su propio estado: así la ciudad
// seleccionada tiene una sola fuente de verdad y el backend la recibe por
// el mismo filtro de siempre.
defineExpose({
  setField(key, ids) {
    if (!(key in selected.value)) return;
    selected.value[key] = optionsFor(key).filter(option =>
      ids.includes(option.id)
    );
  },
});

const clearAllFilters = () => {
  FILTER_FIELDS.forEach(field => {
    selected.value[field.key] = [];
  });
  selectedCompare.value = null;
};
</script>

<template>
  <div class="flex flex-col gap-3 mb-4">
    <div class="flex flex-wrap items-center gap-2">
      <template v-if="!hideDateRange">
        <div class="flex items-center gap-1">
          <span class="text-xs text-n-slate-10">
            {{ t('MAZDA_REPORT.FILTERS.DATE_RANGE') }}
          </span>
          <WootDatePicker
            v-model:date-range="customDateRange"
            v-model:range-type="selectedDateRange"
            @date-range-changed="onDateRangeChange"
          />
        </div>
        <div v-if="isCompareVisible" class="flex items-center gap-1">
          <span class="text-xs text-n-slate-10">
            {{ t('MAZDA_REPORT.FILTERS.COMPARE') }}
          </span>
          <SingleSelect
            v-model="selectedCompare"
            :options="COMPARE_OPTIONS"
            disable-search
          />
        </div>
      </template>
      <div
        v-for="field in lockedFields"
        :key="`locked-${field.key}`"
        class="flex items-center gap-1"
        :title="t('MAZDA_REPORT.FILTERS.LOCKED_HINT')"
      >
        <span class="text-xs text-n-slate-10">{{ field.label }}</span>
        <span
          class="inline-flex items-center gap-1 h-8 px-3 rounded-lg text-sm bg-n-alpha-2 text-n-slate-11"
        >
          <Icon icon="i-lucide-lock" class="size-3" />
          {{ (lockedScope[field.key] || []).join(', ') }}
        </span>
      </div>
      <div
        v-for="field in visibleFields"
        :key="field.key"
        class="flex items-center gap-1"
      >
        <span class="text-xs text-n-slate-10">{{ field.label }}</span>
        <MultiSelect
          v-model="selected[field.key]"
          :options="optionsFor(field.key)"
        />
      </div>
      <Button
        ghost
        slate
        xs
        :icon="showAllFilters ? 'i-lucide-chevron-up' : 'i-lucide-chevron-down'"
        :label="
          showAllFilters
            ? t('MAZDA_REPORT.FILTERS.SHOW_LESS')
            : t('MAZDA_REPORT.FILTERS.SHOW_MORE', { count: hiddenFilterCount })
        "
        @click="showAllFilters = !showAllFilters"
      />
    </div>
    <div v-if="hasActiveFilters" class="flex">
      <Button
        ghost
        slate
        xs
        icon="i-lucide-x"
        :label="t('MAZDA_REPORT.FILTERS.CLEAR_ALL')"
        @click="clearAllFilters"
      />
    </div>
  </div>
</template>
