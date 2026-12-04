<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { BarChart, LineChart } from '@chatwoot/viz';

const props = defineProps({
  data: {
    type: Object,
    default: () => ({ months: [], types: [], matrix: [], cumulative: [] }),
  },
});

const { t } = useI18n();

const PALETTE = [
  '#2563EB',
  '#059669',
  '#D97706',
  '#DC2626',
  '#7C3AED',
  '#DB2777',
  '#0891B2',
  '#4F46E5',
];

const colorFor = index => PALETTE[index % PALETTE.length];

const chartWidth = computed(() => Math.max(props.data.months.length * 90, 480));

const barData = computed(() => ({
  categories: props.data.months,
  series: props.data.types.map((type, typeIndex) => ({
    id: type,
    label: type,
    color: colorFor(typeIndex),
    data: props.data.months.map(
      (_month, monthIndex) => props.data.matrix[monthIndex][typeIndex]
    ),
  })),
}));

const lineData = computed(() => ({
  categories: props.data.months,
  series: [
    {
      id: 'cumulative',
      label: t('MAZDA_REPORT.OPPORTUNITIES.MONTHLY_CUMULATIVE'),
      color: '#2563EB',
      data: props.data.cumulative,
    },
  ],
}));
</script>

<template>
  <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
    <div class="bg-n-solid-1 border border-n-weak rounded-xl p-4">
      <h3 class="text-sm font-medium text-n-slate-12 mb-3">
        {{ t('MAZDA_REPORT.OPPORTUNITIES.BY_MONTH_AND_TYPE') }}
      </h3>
      <div v-if="data.months.length" class="overflow-x-auto">
        <BarChart
          :data="barData"
          :width="chartWidth"
          :height="300"
          stacked
          :aria-label="t('MAZDA_REPORT.OPPORTUNITIES.BY_MONTH_AND_TYPE')"
        />
      </div>
      <p v-else class="text-sm text-n-slate-10 py-4 text-center">
        {{ t('MAZDA_REPORT.EMPTY_STATE') }}
      </p>
      <div class="flex flex-wrap items-center gap-3 mt-3">
        <div
          v-for="(type, index) in data.types"
          :key="type"
          class="flex items-center gap-1.5"
        >
          <span
            class="rounded-full size-2 shrink-0"
            :style="{ backgroundColor: colorFor(index) }"
          />
          <span class="text-xs text-n-slate-11">{{ type }}</span>
        </div>
      </div>
    </div>
    <div class="bg-n-solid-1 border border-n-weak rounded-xl p-4">
      <h3 class="text-sm font-medium text-n-slate-12 mb-3">
        {{ t('MAZDA_REPORT.OPPORTUNITIES.MONTHLY_CUMULATIVE_TITLE') }}
      </h3>
      <div v-if="data.months.length" class="overflow-x-auto">
        <LineChart
          :data="lineData"
          :width="chartWidth"
          :height="300"
          :show-values="false"
          :aria-label="t('MAZDA_REPORT.OPPORTUNITIES.MONTHLY_CUMULATIVE_TITLE')"
        />
      </div>
      <p v-else class="text-sm text-n-slate-10 py-4 text-center">
        {{ t('MAZDA_REPORT.EMPTY_STATE') }}
      </p>
    </div>
  </div>
</template>
