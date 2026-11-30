<script setup>
import { ref, computed, onMounted, nextTick, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useStore, useMapGetter } from 'dashboard/composables/store';
import Button from 'dashboard/components-next/button/Button.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import ContactsForm from 'dashboard/components-next/Contacts/ContactsForm/ContactsForm.vue';
import calendarioWaitlistEntriesAPI from 'dashboard/api/calendarioWaitlistEntries';
import { classifyContactQuery } from '../helpers/classifyContactQuery';
import { splitName } from '@chatwoot/utils';
import { GRID_FONT_CLASS } from '../helpers/excelGridStyles';

const props = defineProps({
  show: { type: Boolean, default: false },
  // Modo "inline": se usa cuando Agendas esta expandida y este panel vive
  // al lado de la tarjeta de dias en vez de como drawer superpuesto -- el
  // contenido es el mismo, solo cambian las clases del wrapper.
  inline: { type: Boolean, default: false },
  // Solo en modo inline: acota la lista a un profesional (el de la pestana
  // activa en Agendas) -- en modo drawer sigue mostrando todos.
  professionalId: { type: [Number, String], default: null },
  // Solo en modo inline: el filtro de servicio pasa a ser compartido con
  // Agendas (ver effectiveServiceId mas abajo) en vez del ref interno.
  serviceId: { type: [Number, String], default: null },
  // Pedido explicito del usuario: desde el panel lateral de una conversacion
  // (boton "agregar a lista de espera" junto a "agendar cita" en
  // ContactInfo.vue), el contacto ya esta seleccionado -- al abrir, salta
  // directo al formulario de agregar con el contacto fijo, en vez de la
  // busqueda normal.
  presetContact: { type: Object, default: null },
});

const emit = defineEmits(['close', 'book', 'update:serviceId']);

// Paciente | Telefono | Entidad | Servicio | Profesional | Notas | Dias en
// espera | Agendar | Editar | Eliminar.
const WAITLIST_GRID_COLUMNS_CLASS =
  'grid-cols-[minmax(0,1.1fr)_5rem_minmax(0,0.8fr)_minmax(0,1fr)_minmax(0,1fr)_minmax(0,1.3fr)_3.5rem_3.75rem_1.25rem_1.25rem]';

const { t } = useI18n();
const store = useStore();

const rawEntries = useMapGetter('calendarioWaitlistEntries/getWaitlistEntries');
const uiFlags = useMapGetter('calendarioWaitlistEntries/getUIFlags');
const professionals = useMapGetter('calendarioProfessionals/getProfessionals');
const services = useMapGetter('calendarioServices/getServices');
const contactResults = useMapGetter('contacts/getContacts');

const showDeletePopup = ref(false);
const removingEntry = ref(null);

// --- Filtro y orden -------------------------------------------------------
// Antiguedad por defecto (mas dias esperando primero) -- es el caso de uso
// que el personal describio: priorizar a quien lleva mas tiempo, sobre todo
// a quienes volvieron por una cancelacion.
const filterOrigin = ref('');
const localServiceId = ref('');
const sortBy = ref('oldest');

// En modo inline el filtro de servicio vive en el padre (Agendas) y se
// comparte en ambos sentidos -- cambiar aca o alla actualiza el otro lado.
// En modo drawer sigue siendo un filtro interno normal.
const effectiveServiceId = computed({
  get: () => (props.inline ? props.serviceId || '' : localServiceId.value),
  set: value => {
    if (props.inline) emit('update:serviceId', value);
    else localServiceId.value = value;
  },
});

const originFilterOptions = computed(() => [
  { value: '', label: t('CALENDARIO.WAITLIST.FILTERS.ORIGIN_ALL') },
  { value: 'manual', label: t('CALENDARIO.WAITLIST.FILTERS.ORIGIN_MANUAL') },
  {
    value: 'cancellation',
    label: t('CALENDARIO.WAITLIST.FILTERS.ORIGIN_CANCELLATION'),
  },
]);
const serviceFilterOptions = computed(() => [
  { value: '', label: t('CALENDARIO.WAITLIST.FILTERS.SERVICE_ALL') },
  ...services.value.map(service => ({
    value: service.id,
    label: service.name,
  })),
]);
const sortOptions = computed(() => [
  { value: 'oldest', label: t('CALENDARIO.WAITLIST.FILTERS.SORT_OLDEST') },
  { value: 'newest', label: t('CALENDARIO.WAITLIST.FILTERS.SORT_NEWEST') },
  { value: 'service', label: t('CALENDARIO.WAITLIST.FILTERS.SORT_SERVICE') },
]);

const daysWaiting = entry =>
  Math.max(
    0,
    Math.floor((Date.now() - new Date(entry.created_at).getTime()) / 86400000)
  );

const daysWaitingLabel = entry => {
  const count = daysWaiting(entry);
  return count === 1
    ? t('CALENDARIO.WAITLIST.DAYS_WAITING_ONE', { count })
    : t('CALENDARIO.WAITLIST.DAYS_WAITING_OTHER', { count });
};

const entries = computed(() => {
  let list = [...rawEntries.value];
  if (props.professionalId) {
    list = list.filter(entry => entry.professional_id === props.professionalId);
  }
  if (filterOrigin.value) {
    list = list.filter(entry => entry.origin === filterOrigin.value);
  }
  if (effectiveServiceId.value) {
    list = list.filter(entry => entry.service_id === effectiveServiceId.value);
  }
  if (sortBy.value === 'service') {
    list.sort((a, b) => a.service_name.localeCompare(b.service_name, 'es'));
  } else {
    list.sort((a, b) => new Date(a.created_at) - new Date(b.created_at));
    if (sortBy.value === 'newest') list.reverse();
  }
  return list;
});

const fetchEntries = () => store.dispatch('calendarioWaitlistEntries/get');

// Se recarga cada vez que el panel se abre -- una cita creada desde otra
// pestana pudo haber cumplido (fulfilled) una entrada mientras el panel
// estaba cerrado.
watch(
  () => props.show,
  show => {
    if (show) fetchEntries();
  }
);

onMounted(() => {
  if (props.show) fetchEntries();
});

const book = entry => emit('book', entry);

const confirmRemove = entry => {
  removingEntry.value = entry;
  showDeletePopup.value = true;
};
const closeDeletePopup = () => {
  showDeletePopup.value = false;
};
const confirmDeletion = async () => {
  try {
    await store.dispatch(
      'calendarioWaitlistEntries/delete',
      removingEntry.value.id
    );
  } catch (error) {
    useAlert(t('CALENDARIO.WAITLIST.DELETE_ERROR'));
  } finally {
    closeDeletePopup();
  }
};

// --- Agregar/editar una entrada de la lista de espera --------------------
// Un mismo formulario sirve para crear y editar -- editingEntryId null
// significa "creando", con un id significa "editando esa entrada" (el
// contacto no se puede cambiar al editar, solo servicio/profesional/notas:
// cambiar de paciente seria mas bien borrar y crear una entrada nueva).
const showAddForm = ref(false);
const editingEntryId = ref(null);
const contactQuery = ref('');
const selectedContactId = ref('');
const selectedContactName = ref('');
const newEntryServiceId = ref('');
const newEntryProfessionalId = ref('');
const newEntryNotes = ref('');
const isCreatingEntry = ref(false);
const isDuplicate = ref(false);
let searchTimeout = null;

// --- Crear contacto nuevo sobre la marcha ---------------------------------
// Mismo patron que AppointmentFormContent.vue (flujo de "Agregar cita"):
// si la busqueda no encuentra al contacto, se puede crear uno nuevo sin
// salir del modal. Pedido explicito del usuario: paridad entre ambos flujos.
const showCreateContactForm = ref(false);
const createContactFormRef = ref(null);
const newContact = ref(null);
const isCreatingContact = ref(false);

const openCreateContactForm = () => {
  const classified = classifyContactQuery(contactQuery.value);
  newContact.value = null;
  showCreateContactForm.value = true;
  nextTick(() => {
    const formState = createContactFormRef.value?.state;
    if (!formState) return;
    // ContactsForm separa nombre/apellido internamente (`state.name` es
    // derivado, no editable directo) -- hay que precargar ambos para que
    // el nombre detectado en la busqueda se vea reflejado en los inputs.
    const { firstName, lastName } = splitName(classified.name || '');
    formState.firstName = firstName;
    formState.lastName = lastName;
    formState.name = classified.name || '';
    formState.phoneNumber = classified.phoneNumber || '';
    formState.identifier = classified.identifier || '';
  });
};

const isNewContactInvalid = computed(
  () => !newContact.value || createContactFormRef.value?.isFormInvalid
);

const serviceOptions = computed(() => [
  { value: '', label: t('CALENDARIO.WAITLIST.ADD_FORM.SERVICE_PLACEHOLDER') },
  ...services.value.map(service => ({
    value: service.id,
    label: service.name,
  })),
]);
const professionalOptions = computed(() => [
  {
    value: '',
    label: t('CALENDARIO.WAITLIST.ADD_FORM.PROFESSIONAL_PLACEHOLDER'),
  },
  // Un profesional archivado no deberia recibir entradas nuevas de lista de
  // espera -- mismo criterio que AppointmentFormContent.
  ...professionals.value
    .filter(professional => professional.active)
    .map(professional => ({
      value: professional.id,
      label: professional.name,
    })),
]);

const resetAddForm = () => {
  editingEntryId.value = null;
  contactQuery.value = props.presetContact?.name || '';
  selectedContactId.value = props.presetContact?.id || '';
  selectedContactName.value = props.presetContact?.name || '';
  newEntryServiceId.value = '';
  newEntryProfessionalId.value = '';
  newEntryNotes.value = '';
  isDuplicate.value = false;
  showCreateContactForm.value = false;
};

// Con presetContact, el contacto ya quedo elegido desde la conversacion --
// no tiene sentido permitir buscar/cambiarlo desde aca (mismo criterio que
// al editar una entrada existente).
const contactLocked = computed(
  () => !!editingEntryId.value || !!props.presetContact
);

// Con presetContact, abrir el panel debe saltar directo al formulario de
// agregar (con el contacto ya fijo) en vez de mostrar primero la lista --
// ese es el pedido explicito: "muy simple, agregar servicio y profesional,
// y ya".
watch(
  () => props.show,
  show => {
    if (show && props.presetContact) {
      resetAddForm();
      showAddForm.value = true;
    }
  }
);

const toggleAddForm = () => {
  showAddForm.value = !showAddForm.value;
  if (showAddForm.value) resetAddForm();
};
const closeAddForm = () => {
  showAddForm.value = false;
  resetAddForm();
};

const openEditForm = entry => {
  editingEntryId.value = entry.id;
  selectedContactId.value = entry.contact_id;
  selectedContactName.value = entry.contact_name;
  contactQuery.value = entry.contact_name;
  newEntryServiceId.value = entry.service_id;
  newEntryProfessionalId.value = entry.professional_id;
  newEntryNotes.value = entry.notes || '';
  showAddForm.value = true;
};

const onContactQueryInput = () => {
  selectedContactId.value = '';
  showCreateContactForm.value = false;
  clearTimeout(searchTimeout);
  searchTimeout = setTimeout(() => {
    if (contactQuery.value.trim().length < 2) return;
    store.dispatch('contacts/search', { search: contactQuery.value, page: 1 });
  }, 300);
};

const selectContact = contact => {
  selectedContactId.value = contact.id;
  selectedContactName.value = contact.name;
  contactQuery.value = contact.name;
};

const createContactInline = async () => {
  if (!newContact.value) return;
  isCreatingContact.value = true;
  try {
    const contact = await store.dispatch('contacts/create', newContact.value);
    selectContact(contact);
    showCreateContactForm.value = false;
  } catch (error) {
    // Alertar en vez de crear un duplicado -- si ya existe por documento o
    // telefono, el backend devuelve 422 con el contacto existente.
    useAlert(
      error?.message || t('CALENDARIO.APPOINTMENTS.FORM.CREATE_CONTACT_ERROR')
    );
  } finally {
    isCreatingContact.value = false;
  }
};

const isAddFormInvalid = computed(
  () =>
    !selectedContactId.value ||
    !newEntryServiceId.value ||
    !newEntryProfessionalId.value
);

// Alerta de duplicado -- pedido explicito: "si una persona estaba en lista
// de espera, y la segunda vez que me lo indique, como una etiqueta".
// Mismo contacto + mismo profesional + mismo servicio (decision confirmada
// con el usuario), contando CUALQUIER estado historico (no solo pending --
// ver Api::V1::Accounts::Calendario::WaitlistEntriesController#check_duplicate).
// No aplica mientras se esta EDITANDO una entrada existente: esa entrada
// misma siempre "matchearia" contra si misma, lo cual no es util.
const checkForDuplicate = async () => {
  if (
    editingEntryId.value ||
    !selectedContactId.value ||
    !newEntryServiceId.value ||
    !newEntryProfessionalId.value
  ) {
    isDuplicate.value = false;
    return;
  }
  try {
    const response = await calendarioWaitlistEntriesAPI.checkDuplicate({
      contactId: selectedContactId.value,
      professionalId: newEntryProfessionalId.value,
      serviceId: newEntryServiceId.value,
    });
    isDuplicate.value = response.data.exists;
  } catch (error) {
    isDuplicate.value = false;
  }
};
watch(
  [selectedContactId, newEntryServiceId, newEntryProfessionalId],
  checkForDuplicate
);

const submitAddEntry = async () => {
  if (isCreatingEntry.value) return;
  isCreatingEntry.value = true;
  try {
    if (editingEntryId.value) {
      await store.dispatch('calendarioWaitlistEntries/update', {
        id: editingEntryId.value,
        service_id: newEntryServiceId.value,
        professional_id: newEntryProfessionalId.value,
        notes: newEntryNotes.value,
      });
      useAlert(t('CALENDARIO.WAITLIST.ADD_FORM.EDIT_SUCCESS'));
    } else {
      await store.dispatch('calendarioWaitlistEntries/create', {
        contact_id: selectedContactId.value,
        service_id: newEntryServiceId.value,
        professional_id: newEntryProfessionalId.value,
        notes: newEntryNotes.value,
      });
      useAlert(t('CALENDARIO.WAITLIST.ADD_FORM.SUCCESS'));
    }
    resetAddForm();
    showAddForm.value = false;
  } catch (error) {
    useAlert(
      error?.response?.data?.error || t('CALENDARIO.WAITLIST.ADD_FORM.ERROR')
    );
  } finally {
    isCreatingEntry.value = false;
  }
};

// El padre lo usa en modo inline para refrescar la lista justo despues de
// un quick-book (ahi no hay un `show` que pase de false a true para
// disparar el watch de arriba).
defineExpose({ fetchEntries });
</script>

<template>
  <div
    class="transition-opacity duration-200"
    :class="
      inline
        ? ''
        : `fixed inset-0 z-40 ${
            show
              ? 'bg-n-alpha-black2 backdrop-blur-[2px]'
              : 'pointer-events-none opacity-0'
          }`
    "
    @click.self="!inline && $emit('close')"
  >
    <div
      class="flex flex-col bg-n-solid-1"
      :class="
        inline
          ? 'h-full w-full sm:w-[380px] border border-n-weak rounded-xl overflow-hidden'
          : `fixed top-0 bottom-0 right-0 z-50 w-full sm:w-[420px] border-l border-n-weak shadow-2xl transition-transform duration-200 ease-in-out ${
              show ? 'translate-x-0' : 'translate-x-full pointer-events-none'
            }`
      "
    >
      <div
        class="flex items-center justify-between px-4 py-3 border-b border-n-weak"
      >
        <div class="flex items-center gap-2">
          <h3 class="text-base font-medium text-n-slate-12">
            {{ t('CALENDARIO.WAITLIST.TITLE') }}
          </h3>
          <!-- Contador -- pedido explicito del usuario: "que diga la
          cantidad de personas que están en lista de espera", en rojo para
          que resalte. entries ya viene filtrado por profesional/origen/
          servicio, asi que el numero coincide con lo que se ve abajo. -->
          <span
            v-if="entries.length"
            class="flex items-center justify-center min-w-[20px] h-5 px-1.5 rounded-full bg-n-ruby-9 text-white text-xs font-medium leading-none"
          >
            {{ entries.length }}
          </span>
        </div>
        <div class="flex items-center gap-1">
          <Button
            size="sm"
            variant="faded"
            slate
            icon="i-lucide-plus"
            :label="t('CALENDARIO.WAITLIST.ADD_BUTTON')"
            @click="toggleAddForm"
          />
          <button
            v-if="!inline"
            type="button"
            class="i-lucide-x size-5 text-n-slate-10 hover:text-n-slate-12"
            @click="$emit('close')"
          />
        </div>
      </div>

      <div
        :class="[GRID_FONT_CLASS]"
        class="flex flex-wrap items-end gap-2 p-2 border-b border-n-slate-5"
      >
        <div class="flex flex-col gap-0.5">
          <label class="text-[11px] text-n-slate-11">{{
            t('CALENDARIO.WAITLIST.FILTERS.ORIGIN_LABEL')
          }}</label>
          <select
            v-model="filterOrigin"
            class="h-6 rounded-none border border-n-slate-5 bg-n-solid-1 px-1 text-[11px] leading-none text-n-slate-12"
          >
            <option
              v-for="option in originFilterOptions"
              :key="option.value"
              :value="option.value"
            >
              {{ option.label }}
            </option>
          </select>
        </div>
        <div class="flex flex-col gap-0.5">
          <label class="text-[11px] text-n-slate-11">{{
            t('CALENDARIO.WAITLIST.FILTERS.SERVICE_LABEL')
          }}</label>
          <select
            v-model="effectiveServiceId"
            class="h-6 rounded-none border border-n-slate-5 bg-n-solid-1 px-1 text-[11px] leading-none text-n-slate-12"
          >
            <option
              v-for="option in serviceFilterOptions"
              :key="option.value"
              :value="option.value"
            >
              {{ option.label }}
            </option>
          </select>
        </div>
        <div class="flex flex-col gap-0.5">
          <label class="text-[11px] text-n-slate-11">{{
            t('CALENDARIO.WAITLIST.FILTERS.SORT_LABEL')
          }}</label>
          <select
            v-model="sortBy"
            class="h-6 rounded-none border border-n-slate-5 bg-n-solid-1 px-1 text-[11px] leading-none text-n-slate-12"
          >
            <option
              v-for="option in sortOptions"
              :key="option.value"
              :value="option.value"
            >
              {{ option.label }}
            </option>
          </select>
        </div>
      </div>

      <div class="flex-1 overflow-auto">
        <div v-if="uiFlags.isFetching" class="flex justify-center py-8">
          <Spinner />
        </div>
        <p
          v-else-if="!entries.length"
          class="text-sm text-n-slate-10 text-center py-8"
        >
          {{ t('CALENDARIO.WAITLIST.EMPTY') }}
        </p>
        <div v-else>
          <div
            :class="[WAITLIST_GRID_COLUMNS_CLASS, GRID_FONT_CLASS]"
            class="grid items-center h-6 border-b border-n-slate-5 bg-n-slate-2 text-[11px] font-semibold text-n-slate-11 uppercase tracking-wide sticky top-0 z-10"
          >
            <span
              class="flex items-center h-full px-1.5 border-r border-n-slate-5 truncate"
              >{{ t('CALENDARIO.WAITLIST.TABLE.CONTACT') }}</span
            >
            <span
              class="flex items-center h-full px-1.5 border-r border-n-slate-5 truncate"
              >{{ t('CALENDARIO.WAITLIST.TABLE.PHONE') }}</span
            >
            <span
              class="flex items-center h-full px-1.5 border-r border-n-slate-5 truncate"
              >{{ t('CALENDARIO.WAITLIST.TABLE.PAYER') }}</span
            >
            <span
              class="flex items-center h-full px-1.5 border-r border-n-slate-5 truncate"
              >{{ t('CALENDARIO.WAITLIST.TABLE.SERVICE') }}</span
            >
            <span
              class="flex items-center h-full px-1.5 border-r border-n-slate-5 truncate"
              >{{ t('CALENDARIO.WAITLIST.TABLE.PROFESSIONAL') }}</span
            >
            <span
              class="flex items-center h-full px-1.5 border-r border-n-slate-5 truncate"
              >{{ t('CALENDARIO.WAITLIST.TABLE.NOTES') }}</span
            >
            <span
              class="flex items-center h-full px-1.5 border-r border-n-slate-5 truncate"
              >{{ t('CALENDARIO.WAITLIST.TABLE.DAYS') }}</span
            >
            <span class="flex items-center h-full border-r border-n-slate-5" />
            <span
              class="flex items-center h-full [grid-column:span_2] px-1.5"
              >{{ t('CALENDARIO.WAITLIST.TABLE.ACTIONS') }}</span
            >
          </div>

          <div
            v-for="entry in entries"
            :key="entry.id"
            :class="[WAITLIST_GRID_COLUMNS_CLASS, GRID_FONT_CLASS]"
            class="grid items-stretch h-6 border-b border-n-slate-5 text-xs text-n-slate-12 hover:bg-n-slate-2"
          >
            <span
              :title="entry.contact_name"
              class="flex items-center h-full px-1.5 border-r border-n-slate-5 font-medium truncate"
            >
              {{ entry.contact_name }}
              <span
                v-if="entry.origin === 'cancellation'"
                class="ml-1 text-[10px] font-semibold text-n-amber-11"
                >({{
                  t('CALENDARIO.WAITLIST.ORIGIN_CANCELLATION_BADGE')
                }})</span
              >
            </span>
            <span
              class="flex items-center h-full px-1.5 border-r border-n-slate-5 truncate"
            >
              {{ entry.contact_phone_number }}
            </span>
            <span
              :title="entry.contact_payer_name"
              class="flex items-center h-full px-1.5 border-r border-n-slate-5 truncate"
              :class="!entry.contact_payer_name ? 'text-n-ruby-11' : ''"
            >
              {{
                entry.contact_payer_name || t('CALENDARIO.WAITLIST.NO_PAYER')
              }}
            </span>
            <span
              :title="entry.service_name"
              class="flex items-center h-full px-1.5 border-r border-n-slate-5 truncate"
            >
              {{ entry.service_name }}
            </span>
            <span
              :title="entry.professional_name"
              class="flex items-center h-full px-1.5 border-r border-n-slate-5 truncate"
            >
              {{ entry.professional_name }}
            </span>
            <span
              v-tooltip.top="entry.notes"
              class="flex items-center h-full px-1.5 border-r border-n-slate-5 truncate"
            >
              {{ entry.notes }}
            </span>
            <span
              v-tooltip.top="daysWaitingLabel(entry)"
              class="flex items-center justify-end h-full px-1.5 border-r border-n-slate-5 tabular-nums"
            >
              {{ daysWaiting(entry) }}
            </span>
            <span
              class="flex items-center justify-center h-full border-r border-n-slate-5"
            >
              <button
                type="button"
                class="h-5 px-1 border border-n-slate-5 text-[11px] leading-none text-n-slate-12 hover:bg-n-slate-3"
                @click="book(entry)"
              >
                {{ t('CALENDARIO.WAITLIST.BOOK_BUTTON') }}
              </button>
            </span>
            <span
              class="flex items-center justify-center h-full border-r border-n-slate-5"
            >
              <button
                type="button"
                class="i-lucide-pencil size-3 text-n-slate-10 hover:text-n-slate-12"
                @click="openEditForm(entry)"
              />
            </span>
            <span class="flex items-center justify-center h-full">
              <button
                type="button"
                class="i-lucide-x size-3 text-n-slate-10 hover:text-n-ruby-9"
                @click="confirmRemove(entry)"
              />
            </span>
          </div>
        </div>
      </div>
    </div>

    <!-- Modal, no expansion inline -- pedido explicito del usuario: antes
    esto se renderizaba en flujo normal dentro del panel y empujaba hacia
    abajo los filtros (Origen/Servicio/Ordenar por) cada vez que se editaba
    una entrada, moviendo la pantalla justo cuando el personal esta en medio
    de una operacion. -->
    <woot-modal v-model:show="showAddForm" :on-close="closeAddForm">
      <div class="flex flex-col gap-2 p-4">
        <p class="text-sm font-medium text-n-slate-12">
          {{
            editingEntryId
              ? t('CALENDARIO.WAITLIST.ADD_FORM.EDIT_TITLE')
              : t('CALENDARIO.WAITLIST.ADD_FORM.CREATE_TITLE')
          }}
        </p>

        <label class="text-xs text-n-slate-11">{{
          t('CALENDARIO.WAITLIST.ADD_FORM.CONTACT_LABEL')
        }}</label>
        <input
          v-model="contactQuery"
          :disabled="contactLocked"
          :placeholder="t('CALENDARIO.WAITLIST.ADD_FORM.CONTACT_PLACEHOLDER')"
          class="w-full rounded-lg border border-n-weak bg-transparent px-3 py-2 text-sm disabled:opacity-60"
          @input="onContactQueryInput"
        />
        <ul
          v-if="
            !contactLocked &&
            contactQuery.trim().length >= 2 &&
            !selectedContactId &&
            contactResults.length
          "
          class="flex flex-col gap-0.5 max-h-32 overflow-auto border border-n-weak rounded-lg bg-n-solid-1 p-1"
        >
          <li v-for="contact in contactResults" :key="contact.id">
            <button
              type="button"
              class="w-full text-left text-sm px-2 py-1 rounded hover:bg-n-alpha-1"
              @click="selectContact(contact)"
            >
              {{ contact.name }}
              <span class="text-n-slate-10">{{ contact.phone_number }}</span>
            </button>
          </li>
        </ul>

        <!-- "No encuentro a X, crear contacto nuevo" -- mismo patron que el
        flujo de "Agregar cita" (AppointmentFormContent.vue). Solo aparece si
        la busqueda NO encontro nada -- si ya hay resultados, es porque si
        existe, y este boton no deberia verse (pedido explicito). -->
        <button
          v-if="
            !contactLocked &&
            !selectedContactId &&
            contactQuery.trim().length >= 2 &&
            !contactResults.length &&
            !showCreateContactForm
          "
          type="button"
          class="flex items-center gap-2 w-full text-left text-sm font-medium text-n-blue-text bg-n-blue-2 hover:bg-n-blue-3 border border-n-blue-6 rounded-lg px-3 py-2 transition-colors"
          @click="openCreateContactForm"
        >
          <span class="i-lucide-user-plus size-4 flex-shrink-0" />
          {{
            t('CALENDARIO.APPOINTMENTS.FORM.CREATE_CONTACT_LINK', {
              query: contactQuery,
            })
          }}
        </button>

        <div
          v-if="showCreateContactForm"
          class="flex flex-col gap-3 rounded-lg border border-n-weak p-3"
        >
          <p class="text-xs text-n-slate-11">
            {{ t('CALENDARIO.APPOINTMENTS.FORM.CREATE_CONTACT_TITLE') }}
          </p>
          <ContactsForm
            ref="createContactFormRef"
            is-new-contact
            @update="value => (newContact = value)"
          />
          <div class="flex items-center justify-end gap-2">
            <Button
              faded
              slate
              size="sm"
              type="button"
              :label="t('CALENDARIO.APPOINTMENTS.FORM.CANCEL')"
              @click="showCreateContactForm = false"
            />
            <Button
              size="sm"
              type="button"
              :label="t('CALENDARIO.APPOINTMENTS.FORM.CREATE_CONTACT_SUBMIT')"
              :is-loading="isCreatingContact"
              :disabled="isNewContactInvalid"
              @click="createContactInline"
            />
          </div>
        </div>

        <label class="text-xs text-n-slate-11">{{
          t('CALENDARIO.WAITLIST.ADD_FORM.SERVICE_LABEL')
        }}</label>
        <Select v-model="newEntryServiceId" :options="serviceOptions" />

        <label class="text-xs text-n-slate-11">{{
          t('CALENDARIO.WAITLIST.ADD_FORM.PROFESSIONAL_LABEL')
        }}</label>
        <Select
          v-model="newEntryProfessionalId"
          :options="professionalOptions"
        />

        <!-- Alerta de duplicado -- pedido explicito del usuario. -->
        <p
          v-if="isDuplicate"
          class="flex items-center gap-1.5 text-xs font-medium text-n-ruby-11 bg-n-ruby-3 rounded-lg px-2.5 py-2"
        >
          <span class="i-lucide-alert-triangle size-3.5 flex-shrink-0" />
          {{ t('CALENDARIO.WAITLIST.ADD_FORM.DUPLICATE_WARNING') }}
        </p>

        <label class="text-xs text-n-slate-11">{{
          t('CALENDARIO.WAITLIST.ADD_FORM.NOTES_LABEL')
        }}</label>
        <textarea
          v-model="newEntryNotes"
          rows="2"
          class="w-full rounded-lg border border-n-weak bg-transparent px-3 py-2 text-sm"
        />

        <div class="flex items-center justify-end gap-2 mt-1">
          <Button
            faded
            slate
            size="sm"
            type="button"
            :label="t('CALENDARIO.APPOINTMENTS.FORM.CANCEL')"
            @click="closeAddForm"
          />
          <Button
            size="sm"
            :label="
              editingEntryId
                ? t('CALENDARIO.WAITLIST.ADD_FORM.SAVE')
                : t('CALENDARIO.WAITLIST.ADD_FORM.SUBMIT')
            "
            :is-loading="isCreatingEntry"
            :disabled="isAddFormInvalid || isCreatingEntry"
            @click="submitAddEntry"
          />
        </div>
      </div>
    </woot-modal>

    <woot-delete-modal
      v-model:show="showDeletePopup"
      :on-close="closeDeletePopup"
      :on-confirm="confirmDeletion"
      :title="t('CALENDARIO.WAITLIST.DELETE_CONFIRM.TITLE')"
      :message="t('CALENDARIO.WAITLIST.DELETE_CONFIRM.MESSAGE')"
      :confirm-text="t('CALENDARIO.WAITLIST.DELETE_CONFIRM.CONFIRM')"
      :reject-text="t('CALENDARIO.WAITLIST.DELETE_CONFIRM.CANCEL')"
    />
  </div>
</template>
