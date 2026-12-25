<script setup>
import { useTemplateRef } from 'vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import MazdaDrilldownTable from './MazdaDrilldownTable.vue';

defineProps({
  title: { type: String, default: '' },
  rows: { type: Array, default: () => [] },
  isLoading: { type: Boolean, default: false },
  total: { type: Number, default: null },
});

const dialogRef = useTemplateRef('dialogRef');
defineExpose({
  open: () => dialogRef.value?.open(),
  close: () => dialogRef.value?.close(),
});
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="title"
    width="3xl"
    :show-cancel-button="false"
    :show-confirm-button="false"
  >
    <MazdaDrilldownTable
      :title="title"
      :rows="rows"
      :is-loading="isLoading"
      :total="total"
    />
  </Dialog>
</template>
