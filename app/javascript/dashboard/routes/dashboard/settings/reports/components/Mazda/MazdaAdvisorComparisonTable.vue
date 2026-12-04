<script setup>
import { ref, computed } from 'vue';
import { useI18n } from 'vue-i18n';
import Icon from 'dashboard/components-next/icon/Icon.vue';

const props = defineProps({
  rows: { type: Array, default: () => [] },
});

const emit = defineEmits(['drilldown']);

const { t } = useI18n();

// El backend manda status_breakdown con las llaves en el orden real del
// flujo del pedido (Radicado..Cerrado); se usa la primera fila como fuente
// de verdad de las columnas en vez de hardcodear la lista en el frontend.
const statusColumns = computed(() =>
  props.rows[0] ? Object.keys(props.rows[0].status_breakdown) : []
);

const COLUMNS = computed(() => [
  { key: 'advisor', label: t('MAZDA_REPORT.FILTERS.ADVISOR') },
  {
    key: 'opportunities_count',
    label: t('MAZDA_REPORT.ADVISORS.OPPORTUNITIES_COUNT'),
  },
  { key: 'orders_count', label: t('MAZDA_REPORT.ADVISORS.ORDERS_COUNT') },
  ...statusColumns.value.map(status => ({ key: status, label: status })),
]);

const sortKey = ref('orders_count');
const sortDesc = ref(true);

const toggleSort = key => {
  if (sortKey.value === key) {
    sortDesc.value = !sortDesc.value;
  } else {
    sortKey.value = key;
    sortDesc.value = true;
  }
};

const valueFor = (row, key) =>
  statusColumns.value.includes(key) ? row.status_breakdown[key] : row[key];

const sortedRows = computed(() => {
  const key = sortKey.value;
  return [...props.rows].sort((a, b) => {
    const left = valueFor(a, key);
    const right = valueFor(b, key);
    const comparison =
      typeof left === 'number' && typeof right === 'number'
        ? left - right
        : String(left).localeCompare(String(right));
    return sortDesc.value ? -comparison : comparison;
  });
});

const onAdvisorClick = row => {
  emit('drilldown', {
    source: 'opportunities',
    dimensions: { advisor_name_normalized: row.advisor_key },
    title: `${t('MAZDA_REPORT.FILTERS.ADVISOR')} · ${row.advisor}`,
  });
};

const onStatusClick = (row, status) => {
  if (!row.status_breakdown[status]) return;
  emit('drilldown', {
    source: 'orders',
    dimensions: { advisor_name_normalized: row.advisor_key, status },
    title: `${row.advisor} · ${status}`,
  });
};

const totals = computed(() => ({
  opportunitiesCount: props.rows.reduce(
    (sum, r) => sum + r.opportunities_count,
    0
  ),
  ordersCount: props.rows.reduce((sum, r) => sum + r.orders_count, 0),
  statusTotals: statusColumns.value.map(status =>
    props.rows.reduce((sum, r) => sum + (r.status_breakdown[status] || 0), 0)
  ),
}));
</script>

<template>
  <div class="bg-n-solid-1 border border-n-weak rounded-xl p-4">
    <h3 class="text-sm font-medium text-n-slate-12 mb-3">
      {{ t('MAZDA_REPORT.ADVISOR_COMPARISON.TITLE') }}
    </h3>
    <div v-if="rows.length" class="max-h-[600px] overflow-auto">
      <table class="w-full text-sm">
        <thead class="sticky top-0 z-10 bg-n-solid-1">
          <tr class="text-left text-xs uppercase text-n-slate-10">
            <th
              v-for="col in COLUMNS"
              :key="col.key"
              class="py-1 px-2 cursor-pointer select-none hover:text-n-slate-12 whitespace-nowrap"
              :class="col.key !== 'advisor' && 'text-right'"
              @click="toggleSort(col.key)"
            >
              {{ col.label }}
              <Icon
                v-if="sortKey === col.key"
                :icon="
                  sortDesc ? 'i-lucide-chevron-down' : 'i-lucide-chevron-up'
                "
                class="size-3 inline-block"
              />
            </th>
          </tr>
        </thead>
        <tbody>
          <tr
            v-for="row in sortedRows"
            :key="row.advisor_key"
            class="border-t border-n-weak"
          >
            <td
              class="py-1.5 px-2 text-n-slate-12 cursor-pointer hover:underline"
              @click="onAdvisorClick(row)"
            >
              {{ row.advisor }}
            </td>
            <td class="py-1.5 px-2 text-right tabular-nums">
              {{ row.opportunities_count }}
            </td>
            <td class="py-1.5 px-2 text-right tabular-nums">
              {{ row.orders_count }}
            </td>
            <td
              v-for="status in statusColumns"
              :key="status"
              class="py-1.5 px-2 text-right tabular-nums"
              :class="
                row.status_breakdown[status] && 'cursor-pointer hover:underline'
              "
              @click="onStatusClick(row, status)"
            >
              {{ row.status_breakdown[status] }}
            </td>
          </tr>
        </tbody>
        <tfoot>
          <tr class="border-t-2 border-n-weak font-medium">
            <td class="py-1.5 px-2 text-n-slate-12">
              {{ t('MAZDA_REPORT.TOTAL') }}
            </td>
            <td class="py-1.5 px-2 text-right tabular-nums">
              {{ totals.opportunitiesCount }}
            </td>
            <td class="py-1.5 px-2 text-right tabular-nums">
              {{ totals.ordersCount }}
            </td>
            <td
              v-for="(statusTotal, index) in totals.statusTotals"
              :key="statusColumns[index]"
              class="py-1.5 px-2 text-right tabular-nums"
            >
              {{ statusTotal }}
            </td>
          </tr>
        </tfoot>
      </table>
    </div>
    <p v-else class="text-sm text-n-slate-10 py-4 text-center">
      {{ t('MAZDA_REPORT.EMPTY_STATE') }}
    </p>
  </div>
</template>
