<script setup>
import { useI18n } from 'vue-i18n';

defineProps({
  anomalies: { type: Array, default: () => [] },
});

const emit = defineEmits(['review']);

const { t } = useI18n();

const STATUS_CLASS = {
  pending: 'bg-n-ruby-3 text-n-ruby-11',
  reviewed: 'bg-n-amber-3 text-n-amber-11',
  dismissed: 'bg-n-teal-3 text-n-teal-11',
};

const STATUS_LABEL_KEY = {
  pending: 'MAZDA_REPORT.ANOMALIES.STATUS_PENDING',
  reviewed: 'MAZDA_REPORT.ANOMALIES.STATUS_REVIEWED',
  dismissed: 'MAZDA_REPORT.ANOMALIES.STATUS_DISMISSED',
};

const FLAG_TYPE_LABEL_KEY = {
  advisor_sin_oportunidades:
    'MAZDA_REPORT.ANOMALIES.FLAG_TYPE_ADVISOR_SIN_OPORTUNIDADES',
  ciudad_distinta: 'MAZDA_REPORT.ANOMALIES.FLAG_TYPE_CIUDAD_DISTINTA',
};

// Reglas nuevas solo agregan un flag_type nuevo (ver SPEC.md): si no hay
// traducción todavía, se muestra el slug legible en vez de romper la UI.
const flagTypeLabel = flagType => {
  const key = FLAG_TYPE_LABEL_KEY[flagType];
  return key ? t(key) : flagType.replaceAll('_', ' ');
};
</script>

<template>
  <div class="bg-n-solid-1 border border-n-weak rounded-xl p-4">
    <h3 class="text-sm font-medium text-n-slate-12 mb-3">
      {{ t('MAZDA_REPORT.ANOMALIES.TITLE') }}
    </h3>
    <table v-if="anomalies.length" class="w-full text-sm">
      <thead>
        <tr class="text-left text-xs uppercase text-n-slate-10">
          <th class="py-1">{{ t('MAZDA_REPORT.ANOMALIES.TYPE') }}</th>
          <th class="py-1">{{ t('MAZDA_REPORT.ANOMALIES.SUBJECT') }}</th>
          <th class="py-1">{{ t('MAZDA_REPORT.ANOMALIES.DETAIL') }}</th>
          <th class="py-1">{{ t('MAZDA_REPORT.ANOMALIES.STATUS') }}</th>
        </tr>
      </thead>
      <tbody>
        <tr
          v-for="flag in anomalies"
          :key="flag.id"
          class="border-t border-n-weak align-top"
        >
          <td class="py-1.5 text-n-slate-12">
            {{ flagTypeLabel(flag.flag_type) }}
          </td>
          <td class="py-1.5 text-n-slate-12">{{ flag.subject }}</td>
          <td class="py-1.5 text-n-slate-11">
            {{ flag.description }}
            <span v-if="flag.source_id" class="block text-xs text-n-slate-9">
              {{ flag.source_id }}
            </span>
          </td>
          <td class="py-1.5">
            <span
              class="inline-block rounded-full px-2 py-0.5 text-xs font-medium"
              :class="STATUS_CLASS[flag.status]"
            >
              {{ t(STATUS_LABEL_KEY[flag.status]) }}
            </span>
            <span
              v-if="flag.resolution_note"
              class="block text-xs text-n-slate-9 mt-0.5"
            >
              {{ flag.resolution_note }}
            </span>
            <button
              v-if="flag.status === 'pending'"
              class="text-xs text-n-blue-text underline mt-0.5"
              @click="emit('review', flag)"
            >
              {{ t('MAZDA_REPORT.ANOMALIES.MARK_REVIEWED') }}
            </button>
          </td>
        </tr>
      </tbody>
    </table>
    <p v-else class="text-sm text-n-slate-10 py-4 text-center">
      {{ t('MAZDA_REPORT.ANOMALIES.EMPTY') }}
    </p>
  </div>
</template>
