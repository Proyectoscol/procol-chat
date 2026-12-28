<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';

// Histórico de notas de seguimiento. Las vencidas van arriba porque son las
// únicas que piden acción hoy; las revisadas se hunden al final para que no
// compitan con ellas.
const props = defineProps({
  notes: { type: Array, default: () => [] },
  isLoading: { type: Boolean, default: false },
});

const { t } = useI18n();

const today = new Date().toISOString().slice(0, 10);

const groups = computed(() => {
  const pending = props.notes.filter(note => note.status === 'pending');
  return [
    {
      key: 'overdue',
      label: t('MAZDA_REPORT.NOTES.OVERDUE'),
      tone: 'text-n-ruby-11',
      rows: pending.filter(note => note.review_on <= today),
    },
    {
      key: 'upcoming',
      label: t('MAZDA_REPORT.NOTES.UPCOMING'),
      tone: 'text-n-slate-11',
      rows: pending.filter(note => note.review_on > today),
    },
    {
      key: 'done',
      label: t('MAZDA_REPORT.NOTES.DONE'),
      tone: 'text-n-slate-10',
      rows: props.notes.filter(note => note.status === 'reviewed'),
    },
  ].filter(group => group.rows.length);
});

const formatDate = value =>
  new Intl.DateTimeFormat('es-CO', { dateStyle: 'medium' }).format(
    new Date(`${value.slice(0, 10)}T00:00:00`)
  );

// Solo las cifras con valor: un snapshot de 12 entradas llenaría la tarjeta
// y enterraría el texto de la nota, que es lo que de verdad se lee.
const highlights = note =>
  Object.entries(note.snapshot || {})
    .filter(([, value]) => value !== null && value !== undefined)
    .slice(0, 4);

const cardTitle = key => t(`MAZDA_REPORT.CARDS.TITLES.${key}`);
</script>

<template>
  <div class="flex flex-col gap-4">
    <h3 class="text-sm font-medium text-n-slate-12">
      {{ t('MAZDA_REPORT.NOTES.PANEL_TITLE') }}
    </h3>

    <p v-if="!notes.length && !isLoading" class="text-sm text-n-slate-10">
      {{ t('MAZDA_REPORT.NOTES.EMPTY') }}
    </p>

    <section
      v-for="group in groups"
      :key="group.key"
      class="flex flex-col gap-2"
    >
      <span class="text-xs uppercase tracking-wide" :class="group.tone">
        {{ group.label }} · {{ group.rows.length }}
      </span>

      <article
        v-for="note in group.rows"
        :key="note.id"
        class="bg-n-solid-1 border border-n-weak rounded-xl p-4 flex flex-col gap-2"
      >
        <div class="flex items-baseline justify-between gap-3 flex-wrap">
          <span class="text-sm font-medium text-n-slate-12">
            {{ note.advisor_name }}
          </span>
          <span class="text-xs" :class="group.tone">
            {{ t('MAZDA_REPORT.NOTES.REVIEW_ON') }}
            {{ formatDate(note.review_on) }}
          </span>
        </div>

        <p class="text-sm text-n-slate-11">{{ note.body }}</p>

        <div v-if="highlights(note).length" class="flex flex-wrap gap-1.5">
          <span
            v-for="[key, value] in highlights(note)"
            :key="key"
            class="text-xs rounded-full bg-n-alpha-2 text-n-slate-11 px-2 py-0.5"
          >
            {{ cardTitle(key) }}: {{ value }}
          </span>
        </div>

        <span class="text-xs text-n-slate-10">
          {{
            t('MAZDA_REPORT.NOTES.AUTHOR', {
              author: note.author_name,
              date: formatDate(note.created_at),
            })
          }}
          <template v-if="note.city"> · {{ note.city }}</template>
        </span>
      </article>
    </section>
  </div>
</template>
