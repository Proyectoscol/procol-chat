<script setup>
import { ref, computed, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { subDays } from 'date-fns';
import WootDatePicker from 'dashboard/components/ui/DatePicker/DatePicker.vue';
import { DATE_RANGE_TYPES } from 'dashboard/components/ui/DatePicker/helpers/DatePickerHelper';
import MultiSelect from 'dashboard/components-next/filter/inputs/MultiSelect.vue';
import Button from 'dashboard/components-next/button/Button.vue';

const props = defineProps({
  filterOptions: { type: Object, default: () => ({}) },
  uploading: { type: String, default: '' },
});

const emit = defineEmits(['change', 'upload']);

const { t } = useI18n();

const customDateRange = ref([subDays(new Date(), 30), new Date()]);
const selectedDateRange = ref(DATE_RANGE_TYPES.LAST_30_DAYS);
const compareMode = ref('none');

const FILTER_FIELDS = [
  { key: 'city', label: t('MAZDA_REPORT.FILTERS.CITY') },
  { key: 'advisor', label: t('MAZDA_REPORT.FILTERS.ADVISOR') },
  { key: 'line', label: t('MAZDA_REPORT.FILTERS.LINE') },
  { key: 'product', label: t('MAZDA_REPORT.FILTERS.PRODUCT') },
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

const fileInput = ref(null);
const pendingFileType = ref('');

const triggerUpload = fileType => {
  pendingFileType.value = fileType;
  fileInput.value.click();
};

const onFileSelected = event => {
  const [file] = event.target.files;
  if (file) emit('upload', { file, fileType: pendingFileType.value });
  event.target.value = '';
};

const payload = computed(() => ({
  since: customDateRange.value[0]?.toISOString().slice(0, 10),
  until: customDateRange.value[1]?.toISOString().slice(0, 10),
  compare: compareMode.value,
  city: selected.value.city.map(o => o.id),
  advisor: selected.value.advisor.map(o => o.id),
  line: selected.value.line.map(o => o.id),
  product: selected.value.product.map(o => o.id),
  opportunity_type: selected.value.opportunity_type.map(o => o.id),
  origin: selected.value.origin.map(o => o.id),
  stage: selected.value.stage.map(o => o.id),
  temperature: selected.value.temperature.map(o => o.id),
}));

watch(payload, value => emit('change', value), { immediate: true, deep: true });
</script>

<template>
  <div class="flex flex-col gap-3 mb-4">
    <div class="flex flex-wrap items-center gap-2">
      <WootDatePicker
        v-model:date-range="customDateRange"
        v-model:range-type="selectedDateRange"
        @date-range-changed="onDateRangeChange"
      />
      <select
        v-model="compareMode"
        class="h-8 text-sm rounded-lg border border-n-weak bg-n-alpha-2 px-2"
      >
        <option value="none">
          {{ t('MAZDA_REPORT.FILTERS.COMPARE_NONE') }}
        </option>
        <option value="previous_period">
          {{ t('MAZDA_REPORT.FILTERS.COMPARE_PREVIOUS') }}
        </option>
        <option value="previous_year">
          {{ t('MAZDA_REPORT.FILTERS.COMPARE_YEAR') }}
        </option>
      </select>
      <div class="flex-1" />
      <Button
        sm
        faded
        slate
        :label="t('MAZDA_REPORT.UPLOAD.ORDERS')"
        :is-loading="uploading === 'pedidos'"
        @click="triggerUpload('pedidos')"
      />
      <Button
        sm
        faded
        slate
        :label="t('MAZDA_REPORT.UPLOAD.OPPORTUNITIES')"
        :is-loading="uploading === 'completitud'"
        @click="triggerUpload('completitud')"
      />
      <input
        ref="fileInput"
        type="file"
        accept=".xlsx"
        class="hidden"
        @change="onFileSelected"
      />
    </div>
    <div class="flex flex-wrap items-center gap-2">
      <div
        v-for="field in FILTER_FIELDS"
        :key="field.key"
        class="flex items-center gap-1"
      >
        <span class="text-xs text-n-slate-10">{{ field.label }}</span>
        <MultiSelect
          v-model="selected[field.key]"
          :options="optionsFor(field.key)"
        />
      </div>
    </div>
  </div>
</template>
