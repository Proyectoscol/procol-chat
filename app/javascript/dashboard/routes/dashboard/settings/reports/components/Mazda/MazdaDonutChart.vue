<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { DonutChart } from '@chatwoot/viz';

const props = defineProps({
  title: { type: String, required: true },
  rows: { type: Array, default: () => [] },
  source: { type: String, default: '' },
  column: { type: String, default: '' },
  // Debe coincidir con el scope que calculó `rows` en el backend
  // (all/won/delivered) — si no, el detalle del clic no corresponde al
  // número mostrado, porque cada scope filtra el rango de fechas por una
  // columna distinta.
  scope: { type: String, default: 'all' },
});

const emit = defineEmits(['drilldown']);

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
  '#CA8A04',
];

const total = computed(() =>
  props.rows.reduce((sum, row) => sum + row.count, 0)
);

const chartData = computed(() => ({
  segments: props.rows.map((row, index) => ({
    id: row.key,
    label: row.key,
    value: row.count,
    color: PALETTE[index % PALETTE.length],
  })),
}));

const isClickable = props.source && props.column;

const onItemClick = point => {
  if (!isClickable) return;
  emit('drilldown', {
    source: props.source,
    dimensions: { [props.column]: point.id },
    title: `${props.title} · ${point.id}`,
    scope: props.scope,
  });
};
</script>

<template>
  <div class="bg-n-solid-1 border border-n-weak rounded-xl p-4">
    <h3 class="text-sm font-medium text-n-slate-12 mb-3">{{ title }}</h3>
    <div v-if="rows.length" class="flex flex-col items-center gap-3">
      <DonutChart
        :data="chartData"
        :diameter="160"
        :thickness="22"
        :show-legend="false"
        :on-item-click="isClickable ? onItemClick : undefined"
        :aria-label="title"
      >
        <template #center>
          <div class="flex flex-col items-center">
            <span class="text-xl font-semibold text-n-slate-12">{{
              total
            }}</span>
          </div>
        </template>
      </DonutChart>
      <div class="flex flex-wrap items-center justify-center gap-x-3 gap-y-1">
        <button
          v-for="(row, index) in rows"
          :key="row.key"
          type="button"
          class="flex items-center gap-1.5 bg-transparent border-0"
          :class="
            isClickable ? 'cursor-pointer hover:underline' : 'cursor-default'
          "
          @click="onItemClick({ id: row.key })"
        >
          <span
            class="rounded-full size-2 shrink-0"
            :style="{ backgroundColor: PALETTE[index % PALETTE.length] }"
          />
          <span class="text-xs text-n-slate-11">
            {{ `${row.key} (${row.count})` }}
          </span>
        </button>
      </div>
    </div>
    <p v-else class="text-sm text-n-slate-10 py-4 text-center">
      {{ t('MAZDA_REPORT.EMPTY_STATE') }}
    </p>
  </div>
</template>
