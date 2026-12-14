<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useStore, useStoreGetters } from 'dashboard/composables/store';
import { useAlert } from 'dashboard/composables';
import Avatar from 'next/avatar/Avatar.vue';
import ComboBox from 'dashboard/components-next/combobox/ComboBox.vue';

const props = defineProps({
  agent: {
    type: Object,
    required: true,
  },
  substitute: {
    type: Object,
    default: null,
  },
});

const store = useStore();
const getters = useStoreGetters();
const { t } = useI18n();

const isSaving = ref(false);

const agentList = computed(() => getters['agents/getAgents'].value);
const substituteOptions = computed(() =>
  agentList.value
    .filter(agent => agent.id !== props.agent.id)
    .map(agent => ({
      value: agent.id,
      label: `${agent.name} (${agent.email})`,
    }))
);

const selectedSubstituteId = computed({
  get: () => props.substitute?.substituteUserId ?? '',
  set: async value => {
    isSaving.value = true;
    try {
      if (!value) {
        await store.dispatch('agentSubstitutes/delete', props.substitute.id);
        useAlert(t('AGENT_LOCK.SUBSTITUTE.REMOVE_SUCCESS_MESSAGE'));
      } else if (props.substitute) {
        await store.dispatch('agentSubstitutes/update', {
          id: props.substitute.id,
          substituteUserId: value,
        });
        useAlert(t('AGENT_LOCK.SUBSTITUTE.SUCCESS_MESSAGE'));
      } else {
        await store.dispatch('agentSubstitutes/create', {
          userId: props.agent.id,
          substituteUserId: value,
        });
        useAlert(t('AGENT_LOCK.SUBSTITUTE.SUCCESS_MESSAGE'));
      }
    } catch (error) {
      useAlert(t('AGENT_LOCK.SUBSTITUTE.ERROR_MESSAGE'));
    } finally {
      isSaving.value = false;
    }
  },
});
</script>

<template>
  <div
    class="flex flex-col gap-4 p-4 rounded-xl border border-n-weak bg-n-background transition-colors duration-200"
  >
    <div class="flex items-center gap-3">
      <Avatar :src="agent.thumbnail" :name="agent.name" :size="48" />
      <div class="flex flex-col min-w-0 flex-1">
        <span class="text-heading-3 text-n-slate-12 truncate">
          {{ agent.name }}
        </span>
        <span class="text-body-main text-n-slate-11 truncate">
          {{ agent.email }}
        </span>
      </div>
    </div>

    <div :class="{ 'opacity-60 pointer-events-none': isSaving }">
      <ComboBox
        v-model="selectedSubstituteId"
        :options="substituteOptions"
        :placeholder="t('AGENT_LOCK.SUBSTITUTE.NO_SUBSTITUTE_PLACEHOLDER')"
        :search-placeholder="t('AGENT_LOCK.SEARCH_PLACEHOLDER')"
      />
    </div>
  </div>
</template>
