<script setup>
import { ref, computed, useTemplateRef } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import mazdaAdvisorNotesAPI from 'dashboard/api/mazda/advisorNotes';

// Crea una nota de seguimiento sobre el asesor que está filtrado ahora
// mismo. No manda las cifras: el servidor las recalcula a partir de los
// filtros y las congela, para que nadie pueda guardar un "antes" que nunca
// existió y luego presumir de mejora.
const props = defineProps({
  advisorKey: { type: String, default: '' },
  advisorName: { type: String, default: '' },
  filters: { type: Object, default: () => ({}) },
  // Nota de la que ésta es seguimiento, al encadenar tras una revisión.
  parentNoteId: { type: Number, default: null },
});

const emit = defineEmits(['created']);

const { t } = useI18n();
const dialogRef = useTemplateRef('dialogRef');
const body = ref('');
const reviewOn = ref('');
const saving = ref(false);

const canSave = computed(
  () => body.value.trim().length > 0 && reviewOn.value && !saving.value
);

defineExpose({
  open: () => {
    body.value = '';
    reviewOn.value = '';
    dialogRef.value?.open();
  },
});

const save = async () => {
  if (!canSave.value) return;
  saving.value = true;
  try {
    await mazdaAdvisorNotesAPI.create({
      advisor: props.advisorKey,
      body: body.value.trim(),
      review_on: reviewOn.value,
      parent_note_id: props.parentNoteId || undefined,
      filters: props.filters,
    });
    useAlert(t('MAZDA_REPORT.NOTES.CREATED'));
    emit('created');
    dialogRef.value?.close();
  } catch (error) {
    useAlert(t('MAZDA_REPORT.NOTES.CREATE_ERROR'));
  } finally {
    saving.value = false;
  }
};
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="t('MAZDA_REPORT.NOTES.DIALOG_TITLE', { advisor: advisorName })"
    :confirm-button-label="t('MAZDA_REPORT.NOTES.SAVE')"
    :disable-confirm-button="!canSave"
    @confirm="save"
  >
    <div class="flex flex-col gap-4">
      <p class="text-xs text-n-slate-10 -mt-2">
        {{ t('MAZDA_REPORT.NOTES.SNAPSHOT_HINT') }}
      </p>

      <label class="flex flex-col gap-1 text-sm text-n-slate-12">
        {{ t('MAZDA_REPORT.NOTES.BODY_LABEL') }}
        <textarea
          v-model="body"
          rows="4"
          class="w-full rounded-lg border border-n-weak bg-n-background p-2 text-sm"
          :placeholder="t('MAZDA_REPORT.NOTES.BODY_PLACEHOLDER')"
        />
      </label>

      <label class="flex flex-col gap-1 text-sm text-n-slate-12">
        {{ t('MAZDA_REPORT.NOTES.REVIEW_ON_LABEL') }}
        <input
          v-model="reviewOn"
          type="date"
          class="w-full rounded-lg border border-n-weak bg-n-background p-2 text-sm"
        />
        <span class="text-xs text-n-slate-10">
          {{ t('MAZDA_REPORT.NOTES.REVIEW_ON_HINT') }}
        </span>
      </label>
    </div>
  </Dialog>
</template>
