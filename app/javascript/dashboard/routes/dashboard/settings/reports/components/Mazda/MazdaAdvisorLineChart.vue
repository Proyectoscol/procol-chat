<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { BarChart } from '@chatwoot/viz';

const props = defineProps({
  data: {
    type: Object,
    default: () => ({ advisors: [], lines: [], matrix: [] }),
  },
  title: { type: String, default: '' },
  hint: { type: String, default: '' },
  // Debe coincidir con el scope que calculó `data` en el backend
  // (all/delivered) — si no, el detalle del clic no corresponde al número
  // mostrado, porque cada scope filtra el rango de fechas por una columna
  // distinta (order_date/delivery_date). Solo aplica cuando source es
  // 'orders'; se ignora para 'invoices'.
  scope: { type: String, default: 'all' },
  source: { type: String, default: 'orders' },
});

const emit = defineEmits(['drilldown']);

const { t } = useI18n();

// Colores sólidos y distinguibles entre sí — nada de tonos claros que se
// confundan con blanco/negro en el gráfico.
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

const colorFor = index => PALETTE[index % PALETTE.length];

// Geometría exacta que usa @chatwoot/viz/BarChart internamente (padding y
// band-scale), replicada para poder dibujar overlays (totales, nombre
// clickeable, tooltip propio) alineados con cada barra sin acceso a su
// estado interno.
const CHART_HEIGHT = 400;
const PLOT_LEFT = 52;
const PLOT_RIGHT_INSET = 20;
const PLOT_TOP = 28;
const PLOT_BOTTOM_INSET = 52;

const chartWidth = computed(() =>
  Math.max(props.data.advisors.length * 56, 720)
);

const step = computed(
  () =>
    (chartWidth.value - PLOT_LEFT - PLOT_RIGHT_INSET) /
    Math.max(props.data.advisors.length, 1)
);

const plotBottom = CHART_HEIGHT - PLOT_BOTTOM_INSET;
const plotHeight = plotBottom - PLOT_TOP;

const centerX = index => PLOT_LEFT + step.value * (index + 0.5);

const totals = computed(() =>
  props.data.matrix.map(row => row.reduce((sum, value) => sum + value, 0))
);

// 15% de aire arriba de la barra más alta para que su etiqueta de total no
// se corte contra el borde del gráfico.
const yMax = computed(() => Math.max(1, ...totals.value) * 1.15);
const yDomain = computed(() => [0, yMax.value]);

const topY = index =>
  plotBottom - (totals.value[index] / yMax.value) * plotHeight;

const chartData = computed(() => ({
  categories: props.data.advisors,
  series: props.data.lines.map((line, lineIndex) => ({
    id: line,
    label: line,
    color: colorFor(lineIndex),
    data: props.data.advisors.map(
      (_advisor, advisorIndex) => props.data.matrix[advisorIndex][lineIndex]
    ),
  })),
}));

const onItemClick = point => {
  emit('drilldown', {
    source: props.source,
    dimensions: {
      advisor_name_normalized: point.category.key,
      line: point.seriesId,
    },
    title: `${point.category.name} · ${point.seriesId}`,
    scope: props.scope,
  });
};

const onAdvisorNameClick = index => {
  const advisor = props.data.advisors[index];
  emit('drilldown', {
    source: props.source,
    dimensions: { advisor_name_normalized: advisor.key },
    title: advisor.name,
    scope: props.scope,
  });
};

// BarChart no expone un evento de hover, así que se detecta por los
// data-attributes que ya trae cada segmento en su propio DOM.
const hoverIndex = ref(null);

const onPointerOver = event => {
  const group = event.target.closest('[data-point-index]');
  hoverIndex.value = group ? Number(group.dataset.pointIndex) : null;
};

const onPointerLeave = () => {
  hoverIndex.value = null;
};

// Las líneas están en orden de abajo hacia arriba en la barra (igual que el
// apilado); se listan en el tooltip de arriba hacia abajo en ese mismo
// sentido visual (la de más arriba en la barra, primera en la lista).
const tooltipRows = computed(() => {
  if (hoverIndex.value === null) return [];
  const total = totals.value[hoverIndex.value];
  return props.data.lines
    .map((line, lineIndex) => {
      const value = props.data.matrix[hoverIndex.value][lineIndex];
      return {
        label: line,
        value,
        pct: total ? Math.round((value / total) * 1000) / 10 : 0,
        color: colorFor(lineIndex),
      };
    })
    .reverse();
});

// Mismo criterio start/center/end que usa la librería para que el tooltip
// no se salga del área visible en la primera o última barra.
const tooltipAlign = computed(() => {
  if (hoverIndex.value === null) return 'center';
  const x = centerX(hoverIndex.value);
  if (x < chartWidth.value * 0.25) return 'start';
  if (x > chartWidth.value * 0.75) return 'end';
  return 'center';
});

const tooltipStyle = computed(() => {
  if (hoverIndex.value === null) return {};
  const x = centerX(hoverIndex.value);
  if (tooltipAlign.value === 'start')
    return { left: `${x}px`, transform: 'translateX(0)' };
  if (tooltipAlign.value === 'end')
    return { left: `${x}px`, transform: 'translateX(-100%)' };
  return { left: `${x}px`, transform: 'translateX(-50%)' };
});
</script>

<template>
  <div class="bg-n-solid-1 border border-n-weak rounded-xl p-4">
    <h3 class="text-sm font-medium text-n-slate-12 mb-1">
      {{ title || t('MAZDA_REPORT.ADVISORS.LINE_CHART_TITLE') }}
    </h3>
    <p class="text-xs text-n-slate-10 mb-3">
      {{ hint || t('MAZDA_REPORT.ADVISORS.LINE_CHART_HINT') }}
    </p>
    <div v-if="data.advisors.length" class="overflow-x-auto">
      <div
        class="relative"
        :style="{ width: `${chartWidth}px`, height: `${CHART_HEIGHT}px` }"
        @pointerover="onPointerOver"
        @pointerleave="onPointerLeave"
      >
        <BarChart
          :data="chartData"
          :width="chartWidth"
          :height="CHART_HEIGHT"
          stacked
          :show-tooltip="false"
          :y-domain="yDomain"
          :category-label="category => category.name"
          :on-item-click="onItemClick"
          :aria-label="title || t('MAZDA_REPORT.ADVISORS.LINE_CHART_TITLE')"
        />

        <!-- Total encima de cada barra -->
        <div class="absolute inset-0 pointer-events-none">
          <span
            v-for="(total, index) in totals"
            :key="`total-${index}`"
            class="absolute text-xs font-semibold text-n-slate-12 -translate-x-1/2"
            :style="{
              left: `${centerX(index)}px`,
              top: `${topY(index) - 18}px`,
            }"
          >
            {{ total }}
          </span>
        </div>

        <!-- Clic en el nombre del asesor: todos los pedidos, todas las líneas -->
        <button
          v-for="(advisor, index) in data.advisors"
          :key="advisor.key ?? index"
          type="button"
          class="absolute bg-transparent border-0 cursor-pointer rounded hover:bg-n-alpha-2 h-[46px]"
          :style="{
            left: `${centerX(index) - step / 2}px`,
            width: `${step}px`,
            top: `${plotBottom + 2}px`,
          }"
          :title="advisor.name"
          @click="onAdvisorNameClick(index)"
        />

        <!-- Tooltip propio: posición vertical siempre fija, con fila de Total -->
        <div
          v-if="hoverIndex !== null"
          class="absolute z-10 top-2 min-w-[11rem] p-3 text-xs border rounded-lg shadow-lg pointer-events-none bg-n-solid-1 border-n-weak"
          :style="tooltipStyle"
        >
          <p class="mb-1.5 font-medium text-n-slate-12">
            {{ data.advisors[hoverIndex].name }}
          </p>
          <div class="flex flex-col gap-1">
            <div
              v-for="row in tooltipRows"
              :key="row.label"
              class="flex items-center justify-between gap-3"
            >
              <span class="flex items-center gap-1.5 text-n-slate-11">
                <span
                  class="rounded-full size-2 shrink-0"
                  :style="{ backgroundColor: row.color }"
                />
                {{ row.label }}
              </span>
              <span class="flex items-baseline gap-1 shrink-0">
                <strong class="font-medium tabular-nums text-n-slate-12">
                  {{ row.value }}
                </strong>
                <span class="tabular-nums text-n-slate-10">
                  {{ `(${row.pct}%)` }}
                </span>
              </span>
            </div>
            <div
              class="flex items-center justify-between gap-3 pt-1 mt-1 font-semibold border-t border-n-weak text-n-slate-12"
            >
              <span>{{ t('MAZDA_REPORT.TOTAL') }}</span>
              <strong class="tabular-nums">{{ totals[hoverIndex] }}</strong>
            </div>
          </div>
        </div>
      </div>
    </div>
    <p v-else class="text-sm text-n-slate-10 py-4 text-center">
      {{ t('MAZDA_REPORT.EMPTY_STATE') }}
    </p>
    <div class="flex flex-wrap items-center gap-3 mt-3">
      <div
        v-for="(line, index) in data.lines"
        :key="line"
        class="flex items-center gap-1.5"
      >
        <span
          class="rounded-full size-2 shrink-0"
          :style="{ backgroundColor: colorFor(index) }"
        />
        <span class="text-xs text-n-slate-11">{{ line }}</span>
      </div>
    </div>
  </div>
</template>
