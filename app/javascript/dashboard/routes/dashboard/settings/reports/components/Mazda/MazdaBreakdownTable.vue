<script setup>
defineProps({
  title: { type: String, required: true },
  keyLabel: { type: String, default: '' },
  rows: { type: Array, default: () => [] },
  limit: { type: Number, default: 0 },
});

const CHART_COLORS = [
  'bg-n-blue-9',
  'bg-n-teal-9',
  'bg-n-amber-9',
  'bg-n-ruby-9',
  'bg-n-violet-9',
  'bg-n-pink-9',
];
</script>

<template>
  <div class="bg-n-solid-1 border border-n-weak rounded-xl p-4">
    <h3 class="text-sm font-medium text-n-slate-12 mb-3">{{ title }}</h3>
    <table v-if="rows.length" class="w-full text-sm">
      <thead>
        <tr class="text-left text-xs uppercase text-n-slate-10">
          <th class="py-1">{{ keyLabel }}</th>
          <th class="py-1 text-right">{{ $t('MAZDA_REPORT.COUNT_SIGN') }}</th>
          <th class="py-1 w-1/3" />
          <th class="py-1 text-right">{{ $t('MAZDA_REPORT.PERCENT_SIGN') }}</th>
        </tr>
      </thead>
      <tbody>
        <tr
          v-for="(row, index) in limit ? rows.slice(0, limit) : rows"
          :key="row.key ?? index"
          class="border-t border-n-weak"
        >
          <td class="py-1.5 text-n-slate-12">
            {{ row.key ?? $t('MAZDA_REPORT.NO_DATA') }}
          </td>
          <td class="py-1.5 text-right tabular-nums">{{ row.count }}</td>
          <td class="py-1.5">
            <div class="h-1.5 rounded-full bg-n-alpha-2 overflow-hidden">
              <div
                class="h-full rounded-full"
                :class="CHART_COLORS[index % CHART_COLORS.length]"
                :style="{ width: `${Math.max(row.pct, 2)}%` }"
              />
            </div>
          </td>
          <td class="py-1.5 text-right tabular-nums text-n-slate-11">
            {{ `${row.pct}%` }}
          </td>
        </tr>
      </tbody>
    </table>
    <p v-else class="text-sm text-n-slate-10 py-4 text-center">
      {{ $t('MAZDA_REPORT.EMPTY_STATE') }}
    </p>
  </div>
</template>
