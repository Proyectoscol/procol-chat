<script setup>
import { ref, computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import Button from 'dashboard/components-next/button/Button.vue';
import mazdaAdvisorNotesAPI from 'dashboard/api/mazda/advisorNotes';

// Histórico de notas de seguimiento. Las vencidas van arriba porque son las
// únicas que piden acción hoy; las revisadas se hunden al final para que no
// compitan con ellas.
const props = defineProps({
  notes: { type: Array, default: () => [] },
  isLoading: { type: Boolean, default: false },
});

const emit = defineEmits(['reviewed', 'chain']);

const { t } = useI18n();

// Nota abierta para revisar. La comparación se pide al abrirla, no al cargar
// el panel: recalcular el periodo siguiente de cada nota de golpe sería una
// consulta por nota para datos que casi nunca se miran todos a la vez.
const openNote = ref(null);
const comparison = ref(null);
const busy = ref(false);

const toggleReview = async note => {
  if (openNote.value === note.id) {
    openNote.value = null;
    return;
  }
  openNote.value = note.id;
  comparison.value = null;
  busy.value = true;
  try {
    const { data } = await mazdaAdvisorNotesAPI.show(note.id);
    comparison.value = data.comparison;
  } catch (error) {
    useAlert(t('MAZDA_REPORT.NOTES.LOAD_ERROR'));
  } finally {
    busy.value = false;
  }
};

const closeWith = async (note, outcome) => {
  busy.value = true;
  try {
    await mazdaAdvisorNotesAPI.review(note.id, outcome);
    useAlert(t('MAZDA_REPORT.NOTES.REVIEWED_OK'));
    openNote.value = null;
    emit('reviewed');
    // Se ofrece encadenar en el momento en que la conversación está fresca,
    // no como un botón suelto que nadie encontraría después.
    emit('chain', note);
  } catch (error) {
    useAlert(t('MAZDA_REPORT.NOTES.REVIEW_ERROR'));
  } finally {
    busy.value = false;
  }
};

// Solo los indicadores que cambiaron o que la nota congeló con valor: listar
// los doce con ceros a ambos lados esconde lo que de verdad se movió.
const comparedRows = computed(() => {
  if (!comparison.value) return [];
  const note = props.notes.find(n => n.id === openNote.value);
  return Object.entries(note?.snapshot || {})
    .map(([key, before]) => ({
      key,
      before,
      after: comparison.value.values[key],
    }))
    .filter(row => row.before !== null || row.after !== null);
});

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

        <div v-if="note.status === 'pending'" class="flex">
          <Button
            ghost
            slate
            xs
            icon="i-lucide-git-compare"
            :label="t('MAZDA_REPORT.NOTES.COMPARE_CTA')"
            @click="toggleReview(note)"
          />
        </div>

        <div
          v-if="openNote === note.id && comparison"
          class="flex flex-col gap-3 border-t border-n-weak pt-3"
        >
          <span class="text-xs text-n-slate-10">
            {{
              t('MAZDA_REPORT.NOTES.PERIOD', {
                since: formatDate(comparison.filters.since),
                until: formatDate(comparison.filters.until),
              })
            }}
          </span>
          <div class="overflow-x-auto">
            <table class="w-full text-xs">
              <thead>
                <tr class="text-left uppercase text-n-slate-10">
                  <th class="py-1 pe-2">
                    {{ t('MAZDA_REPORT.NOTES.INDICATOR') }}
                  </th>
                  <th class="py-1 px-2 text-right">
                    {{ t('MAZDA_REPORT.NOTES.BEFORE') }}
                  </th>
                  <th class="py-1 px-2 text-right">
                    {{ t('MAZDA_REPORT.NOTES.AFTER') }}
                  </th>
                </tr>
              </thead>
              <tbody>
                <tr
                  v-for="row in comparedRows"
                  :key="row.key"
                  class="border-t border-n-weak"
                >
                  <td class="py-1 pe-2 text-n-slate-12">
                    {{ cardTitle(row.key) }}
                  </td>
                  <td class="py-1 px-2 text-right tabular-nums text-n-slate-11">
                    {{ row.before ?? '-' }}
                  </td>
                  <td class="py-1 px-2 text-right tabular-nums text-n-slate-12">
                    {{ row.after ?? '-' }}
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
          <div class="flex flex-wrap items-center gap-2">
            <span class="text-xs text-n-slate-10">
              {{ t('MAZDA_REPORT.NOTES.CLOSE_AS') }}
            </span>
            <Button
              xs
              slate
              :disabled="busy"
              :label="t('MAZDA_REPORT.NOTES.IMPROVED')"
              @click="closeWith(note, 'improved')"
            />
            <Button
              xs
              ghost
              slate
              :disabled="busy"
              :label="t('MAZDA_REPORT.NOTES.WORSENED')"
              @click="closeWith(note, 'worsened')"
            />
            <Button
              xs
              ghost
              slate
              :disabled="busy"
              :label="t('MAZDA_REPORT.NOTES.NO_DATA')"
              @click="closeWith(note, 'no_data')"
            />
          </div>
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
