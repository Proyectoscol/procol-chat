<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';

const props = defineProps({
  title: { type: String, required: true },
  keyLabel: { type: String, default: '' },
  rows: { type: Array, default: () => [] },
  // Filas visibles antes de que la tabla haga scroll interno. NO recorta los
  // datos: se pintan todas y el alto queda fijo, para que el Total del pie
  // cuadre siempre con lo que se puede llegar a ver.
  limit: { type: Number, default: 0 },
  // Cuando se dan ambos, la fila es clickeable y abre el detalle crudo
  // (ver SPEC.md: cada estadística debe poder compararse contra el Excel).
  source: { type: String, default: '' },
  column: { type: String, default: '' },
  // Por defecto "pct" es una participación (count/total): sus filas suman
  // ~100% y el Total las suma. En tablas de completitud "pct" es un
  // PROMEDIO (no una parte de un todo) — ahí el Total debe ser el promedio
  // ponderado por "count", no una suma sin sentido (ej. 99+99+99 ≠ 297%).
  averagePct: { type: Boolean, default: false },
});

const emit = defineEmits(['drilldown']);

const { t } = useI18n();

const CHART_COLORS = [
  'bg-n-blue-9',
  'bg-n-teal-9',
  'bg-n-amber-9',
  'bg-n-ruby-9',
  'bg-n-violet-9',
  'bg-n-pink-9',
];

const isClickable = props.source && props.column;

const onRowClick = row => {
  if (!isClickable || row.key == null) return;
  emit('drilldown', {
    source: props.source,
    dimensions: { [props.column]: row.key },
    title: `${props.title} · ${row.key}`,
  });
};

// Total sobre TODAS las filas (no solo las que entran en el límite), para
// poder verificar que la suma cuadra con el total filtrado arriba.
// Cabecera + `limit` filas + pie. Si no se pide límite, la tabla crece.
const ROW_HEIGHT_REM = 2.1;
const CHROME_HEIGHT_REM = 4.2;

const scrollStyle = computed(() =>
  props.limit
    ? { maxHeight: `${props.limit * ROW_HEIGHT_REM + CHROME_HEIGHT_REM}rem` }
    : undefined
);

const totalCount = computed(() =>
  props.rows.reduce((sum, row) => sum + (row.count || 0), 0)
);
const totalPct = computed(() => {
  if (props.averagePct) {
    const totalWeight = totalCount.value;
    if (!totalWeight) return 0;
    const weightedSum = props.rows.reduce(
      (sum, row) => sum + (Number(row.pct) || 0) * (Number(row.count) || 0),
      0
    );
    return Math.round((weightedSum / totalWeight) * 10) / 10;
  }
  return (
    Math.round(
      props.rows.reduce((sum, row) => sum + (Number(row.pct) || 0), 0) * 10
    ) / 10
  );
});
</script>

<template>
  <div class="bg-n-solid-1 border border-n-weak rounded-xl p-4">
    <h3 class="text-sm font-medium text-n-slate-12 mb-3">{{ title }}</h3>
    <div v-if="rows.length" class="overflow-y-auto" :style="scrollStyle">
      <table class="w-full text-sm">
        <thead class="sticky top-0 z-10 bg-n-solid-1">
          <tr class="text-left text-xs uppercase text-n-slate-10">
            <th class="py-1 px-2">{{ keyLabel }}</th>
            <th class="py-1 px-2 text-right">
              {{ $t('MAZDA_REPORT.COUNT_SIGN') }}
            </th>
            <th class="py-1 px-2 w-1/3" />
            <th class="py-1 px-2 text-right">
              {{ $t('MAZDA_REPORT.PERCENT_SIGN') }}
            </th>
          </tr>
        </thead>
        <tbody>
          <tr
            v-for="(row, index) in rows"
            :key="row.key ?? index"
            class="border-t border-n-weak"
            :class="isClickable && 'cursor-pointer hover:bg-n-alpha-1'"
            @click="onRowClick(row)"
          >
            <td class="py-1.5 px-2 text-n-slate-12">
              {{ row.key ?? $t('MAZDA_REPORT.NO_DATA') }}
            </td>
            <td class="py-1.5 px-2 text-right tabular-nums">{{ row.count }}</td>
            <td class="py-1.5 px-2">
              <div class="h-1.5 rounded-full bg-n-alpha-2 overflow-hidden">
                <div
                  class="h-full rounded-full"
                  :class="CHART_COLORS[index % CHART_COLORS.length]"
                  :style="{ width: `${Math.max(row.pct, 2)}%` }"
                />
              </div>
            </td>
            <td class="py-1.5 px-2 text-right tabular-nums text-n-slate-11">
              {{ `${row.pct}%` }}
            </td>
          </tr>
        </tbody>
        <tfoot class="sticky bottom-0 z-10 bg-n-solid-1">
          <tr class="border-t-2 border-n-weak font-medium">
            <td class="py-1.5 px-2 text-n-slate-12">
              {{ t('MAZDA_REPORT.TOTAL') }}
            </td>
            <td class="py-1.5 px-2 text-right tabular-nums">
              {{ totalCount }}
            </td>
            <td class="py-1.5 px-2" />
            <td class="py-1.5 px-2 text-right tabular-nums text-n-slate-11">
              {{ `${totalPct}%` }}
            </td>
          </tr>
        </tfoot>
      </table>
    </div>
    <p v-else class="text-sm text-n-slate-10 py-4 text-center">
      {{ $t('MAZDA_REPORT.EMPTY_STATE') }}
    </p>
  </div>
</template>
