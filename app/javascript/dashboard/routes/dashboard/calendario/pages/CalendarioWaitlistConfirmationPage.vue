<script setup>
import { ref, computed, watch, onMounted } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useStore, useMapGetter } from 'dashboard/composables/store';
import { INBOX_TYPES, isWhatsAppCapableInbox } from 'dashboard/helper/inbox';
import Select from 'dashboard/components-next/select/Select.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';

const { t } = useI18n();
const store = useStore();

// Un solo registro global por cuenta (a diferencia de los disparadores de
// citas) -- un solo formulario inline, sin lista ni modal.
const setting = useMapGetter(
  'calendarioWaitlistConfirmationSetting/getSetting'
);
const uiFlags = useMapGetter(
  'calendarioWaitlistConfirmationSetting/getUIFlags'
);
const allInboxes = useMapGetter('inboxes/getInboxes');
const getInbox = useMapGetter('inboxes/getInbox');

// Variables disponibles para el mapeo de {{1}}, {{2}}... de la plantilla de
// Twilio -- equivalente de LIQUID_VARIABLE_FIELDS en el formulario de
// disparadores de citas, pero con los campos que tiene sentido mostrar aqui
// (no hay cita todavia, solo una entrada de lista de espera).
const LIQUID_VARIABLE_FIELDS = [
  'contact.name',
  'waitlist_entry.service_name',
  'waitlist_entry.professional_name',
  'waitlist_entry.specialty_name',
  'waitlist_entry.professional_or_specialty_name',
];

// Solo bandejas de WhatsApp vía Twilio -- esta confirmación siempre usa el
// catálogo de plantillas de contenido de Twilio (Twilio::TemplateSyncService),
// nunca el camino de plantillas aprobadas por Meta.
const twilioWhatsappInboxes = computed(() =>
  allInboxes.value.filter(
    inbox =>
      isWhatsAppCapableInbox(inbox) &&
      inbox.channel_type !== INBOX_TYPES.WHATSAPP
  )
);

const inboxId = ref('');
const contentSid = ref('');
const variableMapping = ref({});
const active = ref(true);
const testMode = ref(true);
const isSaving = ref(false);

const inboxOptions = computed(() => [
  { value: '', label: t('CALENDARIO.WAITLIST.CONFIRMATION.INBOX_PLACEHOLDER') },
  ...twilioWhatsappInboxes.value.map(inbox => ({
    value: inbox.id,
    label: inbox.name,
  })),
]);

const twilioTemplates = computed(() => {
  if (!inboxId.value) return [];
  const inboxRecord = getInbox.value(inboxId.value);
  return (inboxRecord?.content_templates?.templates || []).filter(
    template => template.status === 'approved'
  );
});

const selectedTemplate = computed(() =>
  twilioTemplates.value.find(
    template => template.content_sid === contentSid.value
  )
);

const templateVariables = computed(() => {
  const body = selectedTemplate.value?.body || '';
  const matches = [...body.matchAll(/{{\s*(\d+)\s*}}/g)];
  return [...new Set(matches.map(match => match[1]))].sort(
    (a, b) => Number(a) - Number(b)
  );
});

watch(selectedTemplate, template => {
  if (!template) {
    variableMapping.value = {};
    return;
  }
  const mapping = {};
  templateVariables.value.forEach(variable => {
    mapping[variable] = variableMapping.value[variable] || '';
  });
  variableMapping.value = mapping;
});

// Sin plantilla real elegida, no tiene sentido mandar un mensaje de verdad
// -- se fuerza y bloquea test_mode (mismo criterio que el formulario de
// disparadores de citas).
watch(contentSid, value => {
  if (!value) testMode.value = true;
});

const variableBraceLabel = variable => `{{${variable}}}`;

const setFormValues = record => {
  inboxId.value = record?.inbox_id ?? '';
  contentSid.value = record?.content_sid ?? '';
  variableMapping.value = { ...(record?.variable_mapping || {}) };
  active.value = record?.id ? !!record.active : true;
  testMode.value = record?.id ? !!record.test_mode : true;
};

onMounted(async () => {
  try {
    await Promise.all([
      store.dispatch('inboxes/get'),
      store.dispatch('calendarioWaitlistConfirmationSetting/get'),
    ]);
    setFormValues(setting.value);
  } catch (error) {
    useAlert(t('CALENDARIO.WAITLIST.CONFIRMATION.FETCH_ERROR'));
  }
});

const submit = async () => {
  if (isSaving.value) return;
  isSaving.value = true;
  try {
    await store.dispatch('calendarioWaitlistConfirmationSetting/update', {
      inbox_id: inboxId.value || null,
      content_sid: contentSid.value || null,
      friendly_name: selectedTemplate.value?.friendly_name || null,
      variable_mapping: variableMapping.value,
      active: active.value,
      test_mode: testMode.value,
    });
    useAlert(t('CALENDARIO.WAITLIST.CONFIRMATION.SAVE_SUCCESS'));
  } catch (error) {
    useAlert(
      error?.response?.data?.error ||
        t('CALENDARIO.WAITLIST.CONFIRMATION.SAVE_ERROR')
    );
  } finally {
    isSaving.value = false;
  }
};
</script>

<template>
  <div v-if="uiFlags.isFetching" class="flex items-center justify-center py-8">
    <Spinner />
  </div>
  <form v-else class="flex flex-col gap-4 max-w-lg" @submit.prevent="submit">
    <p class="text-sm text-n-slate-11">
      {{ t('CALENDARIO.WAITLIST.CONFIRMATION.DESCRIPTION') }}
    </p>

    <div class="flex flex-col gap-1">
      <label class="text-sm font-medium text-n-slate-12">
        {{ t('CALENDARIO.WAITLIST.CONFIRMATION.INBOX_LABEL') }}
      </label>
      <Select v-model="inboxId" :options="inboxOptions" />
    </div>

    <div v-if="inboxId" class="flex flex-col gap-1">
      <label class="text-sm font-medium text-n-slate-12">
        {{ t('CALENDARIO.WAITLIST.CONFIRMATION.TEMPLATE_LABEL') }}
      </label>
      <Select
        v-model="contentSid"
        :options="[
          {
            value: '',
            label: t('CALENDARIO.WAITLIST.CONFIRMATION.TEMPLATE_PLACEHOLDER'),
          },
          ...twilioTemplates.map(template => ({
            value: template.content_sid,
            label: `${template.friendly_name} (${template.language || ''}) · ${template.category || '?'}`,
          })),
        ]"
      />
      <p v-if="twilioTemplates.length === 0" class="text-xs text-n-ruby-9">
        {{ t('CALENDARIO.WAITLIST.CONFIRMATION.NO_TEMPLATES') }}
      </p>
    </div>

    <div
      v-if="selectedTemplate"
      class="flex flex-col gap-3 rounded-lg bg-n-alpha-black2 p-4"
    >
      <p class="text-sm whitespace-pre-wrap text-n-slate-12">
        {{ selectedTemplate.body }}
      </p>
      <div v-if="templateVariables.length" class="flex flex-col gap-2">
        <p class="text-xs font-semibold text-n-slate-12">
          {{ t('CALENDARIO.WAITLIST.CONFIRMATION.VARIABLES_LABEL') }}
        </p>
        <div
          v-for="variable in templateVariables"
          :key="variable"
          class="flex items-center gap-2"
        >
          <span class="text-xs text-n-slate-11 w-10 flex-shrink-0">
            {{ variableBraceLabel(variable) }}
          </span>
          <Select
            v-model="variableMapping[variable]"
            class="flex-1"
            :options="[
              {
                value: '',
                label: t(
                  'CALENDARIO.WAITLIST.CONFIRMATION.VARIABLE_PLACEHOLDER'
                ),
              },
              ...LIQUID_VARIABLE_FIELDS.map(field => ({
                value: field,
                label: field,
              })),
            ]"
          />
        </div>
      </div>
    </div>

    <div class="flex items-center gap-2">
      <input
        id="waitlist-confirmation-active"
        v-model="active"
        type="checkbox"
      />
      <label for="waitlist-confirmation-active">
        {{ t('CALENDARIO.WAITLIST.CONFIRMATION.ACTIVE_LABEL') }}
      </label>
    </div>

    <div
      class="flex items-start gap-2 rounded-lg border border-n-amber-5 bg-n-amber-2 p-3"
    >
      <input
        id="waitlist-confirmation-test-mode"
        v-model="testMode"
        type="checkbox"
        class="mt-0.5"
        :disabled="!contentSid"
      />
      <label
        for="waitlist-confirmation-test-mode"
        class="flex flex-col gap-0.5"
      >
        <span class="text-sm font-medium text-n-slate-12">
          {{ t('CALENDARIO.WAITLIST.CONFIRMATION.TEST_MODE_LABEL') }}
        </span>
        <span class="text-xs text-n-slate-11">
          {{
            contentSid
              ? t('CALENDARIO.WAITLIST.CONFIRMATION.TEST_MODE_HINT')
              : t('CALENDARIO.WAITLIST.CONFIRMATION.TEST_MODE_FORCED_HINT')
          }}
        </span>
      </label>
    </div>

    <div class="flex justify-end">
      <Button
        type="submit"
        :label="t('CALENDARIO.WAITLIST.CONFIRMATION.SAVE_BUTTON')"
        :is-loading="isSaving"
      />
    </div>
  </form>
</template>
