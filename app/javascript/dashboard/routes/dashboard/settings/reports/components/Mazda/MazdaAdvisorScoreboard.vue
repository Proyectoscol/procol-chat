<script setup>
import { ref, computed, watch } from 'vue';
import { useI18n } from 'vue-i18n';

// Comparador de asesores: se eligen varios y se ven sus resultados lado a
// lado en los mismos indicadores del dashboard, con el mejor resaltado.
//
// El "mejor" depende del indicador, no del número: en días de cierre y en
// pedidos abiertos el mejor es el menor, por eso cada indicador trae su
// propia `direction` desde el backend.
const props = defineProps({
  scoreboard: { type: Object, default: () => ({}) },
  // Asesores del filtro activo: al llegar desde "Comparar" estando dentro de
  // uno, entra ya marcado y solo hay que añadirle con quién compararlo.
  preselected: { type: Array, default: () => [] },
});

const emit = defineEmits(['selectAdvisor', 'update:selected']);

const { t } = useI18n();

const rows = computed(() => props.scoreboard.rows || []);
const indicators = computed(() => props.scoreboard.indicators || []);
const team = computed(() => props.scoreboard.team || {});

const DEFAULT_SELECTION = 3;

const selectedKeys = ref([]);

// Al cambiar de ciudad cambia el grupo de asesores: se vuelve a arrancar
// con los primeros, en vez de dejar seleccionados a los de la ciudad
// anterior (que ya no están en la tabla).
watch(
  rows,
  value => {
    const available = value.map(row => row.advisor_key);
    const kept = selectedKeys.value.filter(key => available.includes(key));
    if (kept.length) {
      selectedKeys.value = kept;
      return;
    }
    const fromFilter = props.preselected.filter(key => available.includes(key));
    selectedKeys.value = fromFilter.length
      ? fromFilter
      : available.slice(0, DEFAULT_SELECTION);
  },
  { immediate: true }
);

const toggleAdvisor = key => {
  selectedKeys.value = selectedKeys.value.includes(key)
    ? selectedKeys.value.filter(selected => selected !== key)
    : [...selectedKeys.value, key];
};

const selectedRows = computed(() =>
  rows.value.filter(row => selectedKeys.value.includes(row.advisor_key))
);

// La selección sale fuera para que la tabla de abajo (oportunidades, pedidos
// y estado) muestre los mismos asesores. Antes cada una iba por su cuenta y
// elegir aquí no afectaba a la otra.
watch(selectedKeys, value => emit('update:selected', [...value]), {
  immediate: true,
});

// Mejor valor por indicador entre los seleccionados. Devuelve null si no
// hay con qué comparar o si todos empatan: resaltar un "mejor" entre dos
// valores iguales es ruido.
const bestByIndicator = computed(() => {
  const best = {};
  indicators.value.forEach(indicator => {
    const values = selectedRows.value
      .map(row => row.values[indicator.key])
      .filter(value => value !== null && value !== undefined);
    if (values.length < 2) return;
    const candidate =
      indicator.direction === 'lower_better'
        ? Math.min(...values)
        : Math.max(...values);
    if (values.every(value => value === candidate)) return;
    best[indicator.key] = candidate;
  });
  return best;
});

const format = (value, indicator) => {
  if (value === null || value === undefined) return t('MAZDA_REPORT.NO_DATA');
  if (indicator.format === 'percent') return `${value}%`;
  if (indicator.format === 'decimal') return String(value);
  return value.toLocaleString('es-CO');
};

const isBest = (row, indicator) =>
  bestByIndicator.value[indicator.key] !== undefined &&
  row.values[indicator.key] === bestByIndicator.value[indicator.key];

const label = indicator => t(`MAZDA_REPORT.CARDS.TITLES.${indicator.key}`);
</script>

<template>
  <div class="flex flex-col gap-4">
    <div class="bg-n-solid-1 border border-n-weak rounded-xl p-4">
      <h3 class="text-sm font-medium text-n-slate-12 mb-1">
        {{ t('MAZDA_REPORT.SCOREBOARD.PICK') }}
      </h3>
      <p class="text-xs text-n-slate-10 mb-3">
        {{ t('MAZDA_REPORT.SCOREBOARD.PICK_HINT') }}
      </p>
      <div class="flex flex-wrap gap-1.5">
        <button
          v-for="row in rows"
          :key="row.advisor_key"
          type="button"
          class="text-xs rounded-full px-2.5 py-1 border transition-colors"
          :class="
            selectedKeys.includes(row.advisor_key)
              ? 'border-n-brand text-n-slate-12 bg-n-alpha-2'
              : 'border-n-weak text-n-slate-11 hover:bg-n-alpha-1'
          "
          @click="toggleAdvisor(row.advisor_key)"
        >
          {{ row.advisor }}
        </button>
      </div>
    </div>

    <div
      v-if="selectedRows.length"
      class="bg-n-solid-1 border border-n-weak rounded-xl p-4"
    >
      <div class="overflow-auto">
        <table class="w-full text-sm">
          <thead>
            <tr class="text-left text-xs uppercase text-n-slate-10">
              <th class="py-1 px-2">
                {{ t('MAZDA_REPORT.SCOREBOARD.INDICATOR') }}
              </th>
              <th
                v-for="row in selectedRows"
                :key="row.advisor_key"
                class="py-1 px-2 text-right"
              >
                <button
                  type="button"
                  class="hover:underline"
                  @click="emit('selectAdvisor', row)"
                >
                  {{ row.advisor }}
                </button>
              </th>
              <th class="py-1 px-2 text-right">
                {{ t('MAZDA_REPORT.SCOREBOARD.TEAM') }}
              </th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="indicator in indicators"
              :key="indicator.key"
              class="border-t border-n-weak"
            >
              <td class="py-1.5 px-2 text-n-slate-12">
                {{ label(indicator) }}
                <span
                  v-if="indicator.direction === 'lower_better'"
                  class="text-n-slate-10 text-xs"
                >
                  {{ t('MAZDA_REPORT.SCOREBOARD.LOWER_BETTER') }}
                </span>
              </td>
              <td
                v-for="row in selectedRows"
                :key="row.advisor_key"
                class="py-1.5 px-2 text-right tabular-nums"
                :class="
                  isBest(row, indicator)
                    ? 'text-n-teal-11 font-semibold'
                    : 'text-n-slate-12'
                "
              >
                {{ format(row.values[indicator.key], indicator) }}
              </td>
              <td class="py-1.5 px-2 text-right tabular-nums text-n-slate-11">
                {{ format(team[indicator.key], indicator) }}
              </td>
            </tr>
          </tbody>
        </table>
      </div>
      <p class="text-xs text-n-slate-10 mt-3">
        {{ t('MAZDA_REPORT.SCOREBOARD.TEAM_NOTE') }}
      </p>
    </div>
    <div v-else class="text-sm text-n-slate-10 text-center py-6">
      {{ t('MAZDA_REPORT.SCOREBOARD.EMPTY') }}
    </div>
  </div>
</template>
