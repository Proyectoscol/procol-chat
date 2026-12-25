<script setup>
import { ref, computed } from 'vue';
import { useI18n } from 'vue-i18n';
import * as XLSX from 'xlsx';
import Icon from 'dashboard/components-next/icon/Icon.vue';
import Button from 'dashboard/components-next/button/Button.vue';

// Tabla de registros del drilldown, con orden por columna y exportación.
// La usan el modal (MazdaDrilldownModal) y el panel de detalle que se abre
// bajo las tarjetas del dashboard, para no duplicar ni el orden ni el
// export en dos sitios.
const props = defineProps({
  title: { type: String, default: '' },
  rows: { type: Array, default: () => [] },
  isLoading: { type: Boolean, default: false },
  // Total real en la base; si supera las filas recibidas, el backend las
  // recortó y hay que decirlo en vez de mostrar un subconjunto en silencio.
  total: { type: Number, default: null },
  maxHeightClass: { type: String, default: 'max-h-[65vh]' },
});

const { t } = useI18n();

const isTruncated = computed(
  () => props.total !== null && props.total > props.rows.length
);

const columns = computed(() =>
  props.rows[0] ? Object.keys(props.rows[0]) : []
);

const humanize = key =>
  key.replace(/_/g, ' ').replace(/\b\w/g, char => char.toUpperCase());

const sortKey = ref(null);
const sortDesc = ref(false);

const toggleSort = key => {
  if (sortKey.value === key) {
    sortDesc.value = !sortDesc.value;
  } else {
    sortKey.value = key;
    sortDesc.value = false;
  }
};

const sortedRows = computed(() => {
  if (!sortKey.value) return props.rows;
  const key = sortKey.value;
  return [...props.rows].sort((a, b) => {
    const left = a[key];
    const right = b[key];
    if (left == null) return 1;
    if (right == null) return -1;
    const comparison =
      typeof left === 'number' && typeof right === 'number'
        ? left - right
        : String(left).localeCompare(String(right));
    return sortDesc.value ? -comparison : comparison;
  });
});

const exportToExcel = () => {
  const headers = columns.value.map(humanize);
  const rowsData = sortedRows.value.map(row =>
    columns.value.map(col => row[col] ?? '')
  );
  const worksheet = XLSX.utils.aoa_to_sheet([headers, ...rowsData]);
  worksheet['!cols'] = headers.map(header => ({
    wch: Math.min(Math.max(header.length, 12), 40),
  }));
  const workbook = XLSX.utils.book_new();
  XLSX.utils.book_append_sheet(workbook, worksheet, 'Detalle');
  const safeName = (props.title || 'detalle')
    .replace(/[\\/:*?"<>|]/g, '')
    .trim();
  XLSX.writeFile(workbook, `${safeName || 'detalle'}.xlsx`);
};
</script>

<template>
  <div class="flex flex-col gap-2">
    <div class="flex items-center justify-between gap-3">
      <p
        class="text-xs"
        :class="isTruncated ? 'text-n-amber-11' : 'text-n-slate-10'"
      >
        {{
          isTruncated
            ? t('MAZDA_REPORT.DRILLDOWN.TRUNCATED', {
                count: rows.length,
                total,
              })
            : t('MAZDA_REPORT.DRILLDOWN.DESCRIPTION', { count: rows.length })
        }}
      </p>
      <Button
        v-if="rows.length"
        ghost
        slate
        xs
        icon="i-lucide-file-down"
        :label="t('MAZDA_REPORT.DRILLDOWN.EXPORT')"
        @click="exportToExcel"
      />
    </div>
    <div
      v-if="rows.length"
      class="overflow-auto border border-n-weak rounded-lg"
      :class="maxHeightClass"
    >
      <table class="w-full text-xs">
        <thead class="sticky top-0 bg-n-solid-2">
          <tr>
            <th
              v-for="col in columns"
              :key="col"
              class="px-2 py-1.5 text-left whitespace-nowrap cursor-pointer select-none hover:bg-n-alpha-1"
              @click="toggleSort(col)"
            >
              {{ humanize(col) }}
              <Icon
                v-if="sortKey === col"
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
            v-for="(row, index) in sortedRows"
            :key="index"
            class="border-t border-n-weak"
          >
            <td
              v-for="col in columns"
              :key="col"
              class="px-2 py-1 whitespace-nowrap text-n-slate-12"
            >
              {{ row[col] ?? 'N/A' }}
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    <p v-else-if="!isLoading" class="text-sm text-n-slate-10 text-center py-6">
      {{ t('MAZDA_REPORT.DRILLDOWN.EMPTY') }}
    </p>
  </div>
</template>
