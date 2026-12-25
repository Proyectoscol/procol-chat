<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';

// Tarjeta de un indicador del dashboard gerencial: valor principal,
// contexto, desglose por la unidad del nivel actual (ciudad o asesor) y una
// alerta que abre el detalle ya filtrado.
//
// La tarjeta entera es seleccionable; la alerta captura el clic aparte para
// abrir su propio subconjunto en vez del total.
const props = defineProps({
  card: { type: Object, required: true },
  isActive: { type: Boolean, default: false },
});

const emit = defineEmits(['select', 'selectAlert', 'selectBreakdown']);

const { t } = useI18n();

const formattedValue = computed(() => {
  const { value, format } = props.card;
  if (value === null || value === undefined) return t('MAZDA_REPORT.NO_DATA');
  if (format === 'percent') return `${value}%`;
  if (format === 'decimal') return String(value);
  return value.toLocaleString('es-CO');
});

// Las barras se dibujan contra el mayor del desglose, no contra el total:
// con tres ciudades repartidas 45/30/25 las barras proporcionales al total
// quedan todas cortas y no se distinguen entre sí.
const maxBreakdownValue = computed(() =>
  Math.max(...props.card.breakdown.map(row => row.value ?? 0), 0)
);

const barWidth = row => {
  if (!maxBreakdownValue.value) return '0%';
  return `${Math.round(((row.value ?? 0) / maxBreakdownValue.value) * 100)}%`;
};

// El dato viene de una corrida de Salesforce con su propia ventana, que no
// es el rango elegido arriba y no se puede recortar. Se dice cuál es en vez
// de dejar que se confunda con el filtro.
const snapshotHint = computed(() => {
  const range = props.card.snapshot_range;
  if (!range) return t('MAZDA_REPORT.CARDS.CURRENT_HINT');
  const fmt = value =>
    new Intl.DateTimeFormat('es-CO', { dateStyle: 'medium' }).format(
      new Date(`${value}T00:00:00`)
    );
  return t('MAZDA_REPORT.CARDS.SNAPSHOT_HINT', {
    start: fmt(range.start),
    end: fmt(range.end),
  });
});

const tr = (scope, key, params) =>
  t(`MAZDA_REPORT.CARDS.${scope}.${key}`, params ?? {});
</script>

<template>
  <component
    :is="card.detail ? 'button' : 'div'"
    :type="card.detail ? 'button' : null"
    class="flex flex-col gap-2 text-left bg-n-solid-1 border rounded-xl p-4 h-full transition-colors"
    :class="[
      isActive ? 'border-n-brand' : 'border-n-weak',
      card.detail ? 'hover:bg-n-alpha-1 cursor-pointer' : 'cursor-default',
    ]"
    @click="card.detail && emit('select', card)"
  >
    <div class="flex items-start justify-between gap-2">
      <span class="text-xs uppercase tracking-wide text-n-slate-10">
        {{ tr('TITLES', card.key) }}
      </span>
      <span
        v-if="card.basis === 'current'"
        class="text-[0.625rem] uppercase text-n-slate-10 border border-n-weak rounded px-1 py-px shrink-0"
        :title="snapshotHint"
      >
        {{ t('MAZDA_REPORT.CARDS.CURRENT') }}
      </span>
    </div>

    <div class="flex items-baseline gap-2 flex-wrap">
      <span class="text-2xl font-semibold text-n-slate-12 tabular-nums">
        {{ formattedValue }}
      </span>
      <span v-if="card.context" class="text-xs text-n-slate-11">
        {{ tr('CONTEXT', card.context.key, card.context) }}
      </span>
    </div>

    <div v-if="card.breakdown.length" class="flex flex-col gap-1 mt-1">
      <span
        v-for="row in card.breakdown"
        :key="row.label"
        class="grid grid-cols-[minmax(0,6rem)_minmax(1.5rem,1fr)_auto] items-center gap-2 text-xs rounded px-1 -mx-1 hover:bg-n-alpha-2"
        :title="row.label"
        @click.stop="emit('selectBreakdown', { card, row })"
      >
        <span class="truncate text-n-slate-11">{{ row.label }}</span>
        <span class="h-1 bg-n-alpha-2 rounded-full overflow-hidden">
          <span
            class="block h-full rounded-full"
            :class="
              card.direction === 'lower_better' ? 'bg-n-amber-9' : 'bg-n-brand'
            "
            :style="{ width: barWidth(row) }"
          />
        </span>
        <span class="text-end tabular-nums text-n-slate-12 min-w-[2rem]">
          {{ row.value }}
        </span>
      </span>
    </div>

    <span
      v-if="card.alert"
      class="text-xs mt-auto pt-1"
      :class="
        card.alert.detail ? 'text-n-ruby-11 hover:underline' : 'text-n-slate-10'
      "
      @click.stop="
        card.alert.detail ? emit('selectAlert', card) : emit('select', card)
      "
    >
      {{ tr('ALERTS', card.alert.key, { count: card.alert.count }) }}
    </span>
  </component>
</template>
