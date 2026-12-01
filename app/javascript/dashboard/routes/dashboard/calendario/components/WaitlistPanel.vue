<script setup>
import { ref, computed, onMounted, nextTick, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useStore, useMapGetter } from 'dashboard/composables/store';
import Button from 'dashboard/components-next/button/Button.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import ContactsForm from 'dashboard/components-next/Contacts/ContactsForm/ContactsForm.vue';
import ContactForm from 'dashboard/routes/dashboard/conversation/contact/ContactForm.vue';
import calendarioWaitlistEntriesAPI from 'dashboard/api/calendarioWaitlistEntries';
import { classifyContactQuery } from '../helpers/classifyContactQuery';
import { splitName } from '@chatwoot/utils';
import { GRID_FONT_CLASS } from '../helpers/excelGridStyles';
import { payerKindOptions as buildPayerKindOptions } from '../helpers/payerKinds';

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

// Sentinel para "sin entidad/EPS" -- un contacto sin payer no tiene ningun
// kind real, no es uno de los 5 valores de Calendario::Payer#kind.
const NO_PAYER_FILTER_VALUE = 'none';

const { t } = useI18n();
const store = useStore();

const rawEntries = useMapGetter('calendarioWaitlistEntries/getWaitlistEntries');
const uiFlags = useMapGetter('calendarioWaitlistEntries/getUIFlags');
const professionals = useMapGetter('calendarioProfessionals/getProfessionals');
const services = useMapGetter('calendarioServices/getServices');
const specialties = useMapGetter('calendarioSpecialties/getSpecialties');
const contactResults = useMapGetter('contacts/getContacts');
const getContactById = useMapGetter('contacts/getContact');
const contactUiFlags = useMapGetter('contacts/getUIFlags');
const waitlistNotes = useMapGetter('calendarioWaitlistNotes/getWaitlistNotes');
const notesUiFlags = useMapGetter('calendarioWaitlistNotes/getUIFlags');

const showDeletePopup = ref(false);
const removingEntry = ref(null);

// --- Filtro y orden -------------------------------------------------------
// Antiguedad por defecto (mas dias esperando primero) -- es el caso de uso
// que el personal describio: priorizar a quien lleva mas tiempo, sobre todo
// a quienes volvieron por una cancelacion.
const filterOrigin = ref('');
const localServiceId = ref('');
const filterPayerKind = ref('');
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
const payerKindFilterOptions = computed(() => [
  { value: '', label: t('CALENDARIO.WAITLIST.FILTERS.PAYER_KIND_ALL') },
  ...buildPayerKindOptions(t),
  {
    value: NO_PAYER_FILTER_VALUE,
    label: t('CALENDARIO.WAITLIST.FILTERS.PAYER_KIND_NONE'),
  },
]);
const sortOptions = computed(() => [
  { value: 'oldest', label: t('CALENDARIO.WAITLIST.FILTERS.SORT_OLDEST') },
  { value: 'newest', label: t('CALENDARIO.WAITLIST.FILTERS.SORT_NEWEST') },
  { value: 'service', label: t('CALENDARIO.WAITLIST.FILTERS.SORT_SERVICE') },
]);

// Mismo mecanismo que el selector de Estado en AppointmentRow.vue: un
// <select> nativo comprimido a 24px renderiza su texto borroso (bug real de
// Chromium a esta altura) -- se muestra el valor como texto plano (siempre
// nitido) + chevron, con el <select> real invisible encima para seguir
// abriendo las opciones nativas al hacer clic. Regla general para TODOS los
// selectores tipo Excel de esta pagina (pedido explicito del usuario).
const originFilterLabel = computed(
  () =>
    originFilterOptions.value.find(opt => opt.value === filterOrigin.value)
      ?.label || ''
);
const serviceFilterLabel = computed(
  () =>
    serviceFilterOptions.value.find(
      opt => opt.value === effectiveServiceId.value
    )?.label || ''
);
const payerKindFilterLabel = computed(
  () =>
    payerKindFilterOptions.value.find(
      opt => opt.value === filterPayerKind.value
    )?.label || ''
);
const sortOptionLabel = computed(
  () => sortOptions.value.find(opt => opt.value === sortBy.value)?.label || ''
);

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

// El profesional de la pestana activa tiene su propia especialidad (si
// tiene una asignada) -- una entrada de lista de espera por especialidad
// debe verse en TODOS los profesionales de esa especialidad, no solo en
// quien la creo (pedido explicito del usuario).
const activeProfessionalSpecialtyId = computed(
  () =>
    professionals.value.find(
      professional => professional.id === props.professionalId
    )?.specialty_id
);

const entries = computed(() => {
  let list = [...rawEntries.value];
  if (props.professionalId) {
    list = list.filter(
      entry =>
        entry.professional_id === props.professionalId ||
        (activeProfessionalSpecialtyId.value &&
          entry.specialty_id === activeProfessionalSpecialtyId.value)
    );
  }
  if (filterOrigin.value) {
    list = list.filter(entry => entry.origin === filterOrigin.value);
  }
  if (effectiveServiceId.value) {
    list = list.filter(entry => entry.service_id === effectiveServiceId.value);
  }
  if (filterPayerKind.value === NO_PAYER_FILTER_VALUE) {
    list = list.filter(entry => !entry.contact_payer_kind);
  } else if (filterPayerKind.value) {
    list = list.filter(
      entry => entry.contact_payer_kind === filterPayerKind.value
    );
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

// Notas generales de la lista de espera -- globales a la cuenta (no por
// profesional/especialidad), pedido explicito del usuario, ej. "No debemos
// agendar nueva EPS porque esta suspendida". Se muestran igual en el panel
// drawer y en el inline porque es el mismo componente.
const fetchNotes = () => store.dispatch('calendarioWaitlistNotes/get');
const newNoteBody = ref('');
const addNote = async () => {
  const body = newNoteBody.value.trim();
  if (!body) return;
  try {
    await store.dispatch('calendarioWaitlistNotes/create', { body });
    newNoteBody.value = '';
  } catch (error) {
    useAlert(t('CALENDARIO.WAITLIST.NOTES.ADD_ERROR'));
  }
};
const removeNote = async noteId => {
  try {
    await store.dispatch('calendarioWaitlistNotes/delete', noteId);
  } catch (error) {
    useAlert(t('CALENDARIO.WAITLIST.NOTES.DELETE_ERROR'));
  }
};

// Se recarga cada vez que el panel se abre -- una cita creada desde otra
// pestana pudo haber cumplido (fulfilled) una entrada mientras el panel
// estaba cerrado.
watch(
  () => props.show,
  show => {
    if (show) {
      fetchEntries();
      fetchNotes();
    }
  }
);

onMounted(() => {
  // El toggle profesional/especialidad necesita la lista de especialidades
  // -- paginas como ContactInfo que usan este panel en modo drawer no la
  // cargan por su cuenta, asi que el panel se asegura de tenerla el mismo.
  store.dispatch('calendarioSpecialties/get');
  if (props.show) {
    fetchEntries();
    fetchNotes();
  }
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
    useAlert(t('CALENDARIO.WAITLIST.DELETE_SUCCESS'));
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
// Alterna entre elegir un profesional puntual o una especialidad entera --
// pedido explicito del usuario: pacientes de primera vez que no les importa
// con cual doctor de la especialidad los atiendan. Nunca ambos a la vez.
const assigneeMode = ref('professional');
const newEntrySpecialtyId = ref('');
const newEntryNotes = ref('');
// Pedido explicito del usuario: a veces se agrega a alguien a la lista de
// espera para agendarle cita de inmediato despues -- en ese caso el mensaje
// "quedaste en lista de espera" no aplica. Por defecto SI se envia (el
// caso normal); solo aparece al CREAR, no al editar (editar nunca reenvia,
// el disparador corre una sola vez al crear la entrada).
const sendConfirmationMessage = ref(true);
const isCreatingEntry = ref(false);
const isDuplicate = ref(false);
// Confirmacion explicita tras un 409 de duplicado pendiente real (mismo
// patron que AppointmentFormContent/force en advertencias de cita) -- la
// alerta de isDuplicate (historico completo) es solo informativa y nunca
// bloquea; esta SI bloquea el primer intento, pero se puede confirmar.
const pendingDuplicateConfirm = ref(false);
let searchTimeout = null;

// --- Crear contacto nuevo sobre la marcha ---------------------------------
// Mismo patron que AppointmentFormContent.vue (flujo de "Agregar cita"):
// si la busqueda no encuentra al contacto, se puede crear uno nuevo sin
// salir del modal. Pedido explicito del usuario: paridad entre ambos flujos.
const showCreateContactForm = ref(false);
const createContactFormRef = ref(null);
const newContact = ref(null);
const isCreatingContact = ref(false);
// Mismo patron que AppointmentFormContent.vue: una vez elegido/creado el
// contacto, se puede confirmar/editar sus datos (documento, telefonos, EPS)
// aqui mismo sin salir del panel -- pedido explicito del usuario ("si el
// cliente ya lo selecciono, deberia darme la posibilidad de editarlo").
const isEditingContact = ref(false);
const selectedContact = computed(() =>
  selectedContactId.value ? getContactById.value(selectedContactId.value) : null
);
// El contacto puede llegar seleccionado (resultado de busqueda, o solo el
// contact_id de una entrada existente) sin su registro completo en el
// store -- se trae antes de poder editarlo aqui mismo. payer_id ===
// undefined es la senal de "vino incompleto" (contacts/search no trae ese
// campo, contacts/show si).
const ensureContactLoaded = contactId => {
  if (!contactId) return;
  if (getContactById.value(contactId)?.payer_id !== undefined) return;
  store.dispatch('contacts/show', { id: contactId });
};
const onContactFormSubmit = async contactItem => {
  await store.dispatch('contacts/update', contactItem);
};
// Mientras el sub-formulario de "crear contacto" esta abierto y TODAVIA no
// se ha creado/seleccionado un contacto real, el resto del formulario
// (servicio, profesional/especialidad, notas, envio de confirmacion,
// boton final) se ve deshabilitado -- pedido explicito del usuario: en la
// practica el personal confundia el boton "Crear contacto" (que guarda al
// PACIENTE) con el boton final "Agregar a la lista" (que guarda la
// ENTRADA), y saltaban directo a este ultimo sin completar el primero.
const contactStepPending = computed(
  () => showCreateContactForm.value && !selectedContactId.value
);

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
const specialtyOptions = computed(() => [
  {
    value: '',
    label: t('CALENDARIO.WAITLIST.ADD_FORM.SPECIALTY_PLACEHOLDER'),
  },
  ...specialties.value.map(specialty => ({
    value: specialty.id,
    label: specialty.name,
  })),
]);

const resetAddForm = () => {
  editingEntryId.value = null;
  contactQuery.value = props.presetContact?.name || '';
  selectedContactId.value = props.presetContact?.id || '';
  selectedContactName.value = props.presetContact?.name || '';
  newEntryServiceId.value = '';
  newEntryProfessionalId.value = '';
  assigneeMode.value = 'professional';
  newEntrySpecialtyId.value = '';
  newEntryNotes.value = '';
  sendConfirmationMessage.value = true;
  isDuplicate.value = false;
  pendingDuplicateConfirm.value = false;
  showCreateContactForm.value = false;
  isEditingContact.value = false;
  ensureContactLoaded(props.presetContact?.id);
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
  assigneeMode.value = entry.professional_id ? 'professional' : 'specialty';
  newEntryProfessionalId.value = entry.professional_id || '';
  newEntrySpecialtyId.value = entry.specialty_id || '';
  newEntryNotes.value = entry.notes || '';
  showAddForm.value = true;
  ensureContactLoaded(entry.contact_id);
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
  isEditingContact.value = false;
  ensureContactLoaded(contact.id);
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

const isAddFormInvalid = computed(() => {
  if (!selectedContactId.value || !newEntryServiceId.value) return true;
  return assigneeMode.value === 'professional'
    ? !newEntryProfessionalId.value
    : !newEntrySpecialtyId.value;
});

// Alerta de duplicado -- pedido explicito: "si una persona estaba en lista
// de espera, y la segunda vez que me lo indique, como una etiqueta".
// Mismo contacto + mismo profesional/especialidad + mismo servicio (bug
// real corregido: antes el backend solo chequeaba profesional puntual, el
// modo especialidad nunca detectaba nada), contando CUALQUIER estado
// historico (no solo pending -- ver
// Api::V1::Accounts::Calendario::WaitlistEntriesController#check_duplicate).
// No aplica mientras se esta EDITANDO una entrada existente: esa entrada
// misma siempre "matchearia" contra si misma, lo cual no es util.
const checkForDuplicate = async () => {
  // Cualquier cambio en los campos que definen el duplicado invalida una
  // confirmacion anterior -- forzar la creacion de un intento viejo (otro
  // contacto/servicio/asignado) no debe heredarse en silencio al nuevo.
  pendingDuplicateConfirm.value = false;
  const assigneeId =
    assigneeMode.value === 'professional'
      ? newEntryProfessionalId.value
      : newEntrySpecialtyId.value;
  if (
    editingEntryId.value ||
    !selectedContactId.value ||
    !newEntryServiceId.value ||
    !assigneeId
  ) {
    isDuplicate.value = false;
    return;
  }
  try {
    const response = await calendarioWaitlistEntriesAPI.checkDuplicate({
      contactId: selectedContactId.value,
      professionalId:
        assigneeMode.value === 'professional' ? assigneeId : undefined,
      specialtyId: assigneeMode.value === 'specialty' ? assigneeId : undefined,
      serviceId: newEntryServiceId.value,
    });
    isDuplicate.value = response.data.exists;
  } catch (error) {
    isDuplicate.value = false;
  }
};
watch(
  [
    selectedContactId,
    newEntryServiceId,
    newEntryProfessionalId,
    newEntrySpecialtyId,
    assigneeMode,
  ],
  checkForDuplicate
);

const submitAddEntry = async () => {
  if (isCreatingEntry.value) return;
  isCreatingEntry.value = true;
  // Mutuamente excluyentes -- cambiar de modo debe limpiar el otro campo
  // para no mandar ambos ids al backend (validacion XOR en el modelo).
  const assigneePayload =
    assigneeMode.value === 'professional'
      ? { professional_id: newEntryProfessionalId.value, specialty_id: null }
      : { specialty_id: newEntrySpecialtyId.value, professional_id: null };
  try {
    if (editingEntryId.value) {
      await store.dispatch('calendarioWaitlistEntries/update', {
        id: editingEntryId.value,
        service_id: newEntryServiceId.value,
        notes: newEntryNotes.value,
        ...assigneePayload,
      });
      useAlert(t('CALENDARIO.WAITLIST.ADD_FORM.EDIT_SUCCESS'));
    } else {
      await store.dispatch('calendarioWaitlistEntries/create', {
        contact_id: selectedContactId.value,
        service_id: newEntryServiceId.value,
        notes: newEntryNotes.value,
        // Si ya se mostro la advertencia de duplicado pendiente para este
        // mismo intento, esta es la confirmacion del usuario -- crear igual.
        force: pendingDuplicateConfirm.value,
        skip_notification: !sendConfirmationMessage.value,
        ...assigneePayload,
      });
      useAlert(t('CALENDARIO.WAITLIST.ADD_FORM.SUCCESS'));
    }
    resetAddForm();
    showAddForm.value = false;
  } catch (error) {
    if (
      error?.response?.status === 409 &&
      error?.response?.data?.warning === 'duplicate_pending'
    ) {
      pendingDuplicateConfirm.value = true;
      useAlert(t('CALENDARIO.WAITLIST.ADD_FORM.DUPLICATE_PENDING_CONFIRM'));
    } else {
      useAlert(
        error?.response?.data?.error || t('CALENDARIO.WAITLIST.ADD_FORM.ERROR')
      );
    }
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
        class="flex items-end gap-2 p-2 border-b border-n-slate-5"
      >
        <div class="flex flex-col gap-0.5 min-w-0 flex-1">
          <label class="text-[11px] text-n-slate-11">{{
            t('CALENDARIO.WAITLIST.FILTERS.ORIGIN_LABEL')
          }}</label>
          <div
            class="relative flex items-center h-6 border border-n-slate-5 bg-n-solid-1 px-1 overflow-hidden"
          >
            <span class="flex-1 truncate pointer-events-none">{{
              originFilterLabel
            }}</span>
            <span
              class="i-lucide-chevron-down size-3 text-n-slate-10 shrink-0 pointer-events-none"
            />
            <select
              v-model="filterOrigin"
              class="absolute inset-0 w-full h-full opacity-0 cursor-pointer"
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
        </div>
        <div class="flex flex-col gap-0.5 min-w-0 flex-1">
          <label class="text-[11px] text-n-slate-11">{{
            t('CALENDARIO.WAITLIST.FILTERS.SERVICE_LABEL')
          }}</label>
          <div
            class="relative flex items-center h-6 border border-n-slate-5 bg-n-solid-1 px-1 overflow-hidden"
          >
            <span class="flex-1 truncate pointer-events-none">{{
              serviceFilterLabel
            }}</span>
            <span
              class="i-lucide-chevron-down size-3 text-n-slate-10 shrink-0 pointer-events-none"
            />
            <select
              v-model="effectiveServiceId"
              class="absolute inset-0 w-full h-full opacity-0 cursor-pointer"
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
        </div>
        <div class="flex flex-col gap-0.5 min-w-0 flex-1">
          <label class="text-[11px] text-n-slate-11">{{
            t('CALENDARIO.WAITLIST.FILTERS.PAYER_KIND_LABEL')
          }}</label>
          <div
            class="relative flex items-center h-6 border border-n-slate-5 bg-n-solid-1 px-1 overflow-hidden"
          >
            <span class="flex-1 truncate pointer-events-none">{{
              payerKindFilterLabel
            }}</span>
            <span
              class="i-lucide-chevron-down size-3 text-n-slate-10 shrink-0 pointer-events-none"
            />
            <select
              v-model="filterPayerKind"
              class="absolute inset-0 w-full h-full opacity-0 cursor-pointer"
            >
              <option
                v-for="option in payerKindFilterOptions"
                :key="option.value"
                :value="option.value"
              >
                {{ option.label }}
              </option>
            </select>
          </div>
        </div>
        <div class="flex flex-col gap-0.5 min-w-0 flex-1">
          <label class="text-[11px] text-n-slate-11">{{
            t('CALENDARIO.WAITLIST.FILTERS.SORT_LABEL')
          }}</label>
          <div
            class="relative flex items-center h-6 border border-n-slate-5 bg-n-solid-1 px-1 overflow-hidden"
          >
            <span class="flex-1 truncate pointer-events-none">{{
              sortOptionLabel
            }}</span>
            <span
              class="i-lucide-chevron-down size-3 text-n-slate-10 shrink-0 pointer-events-none"
            />
            <select
              v-model="sortBy"
              class="absolute inset-0 w-full h-full opacity-0 cursor-pointer"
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
      </div>

      <!-- Notas generales -- pedido explicito: "donde va a ordenar por
      ahora, ponemos notas", en el espacio que dejo libre mover Ordenar por
      a la fila de arriba. Globales a la cuenta, lista corta con
      agregar/eliminar (sin edicion in-place). -->
      <div
        :class="[GRID_FONT_CLASS]"
        class="flex flex-col gap-1 p-2 border-b border-n-slate-5"
      >
        <label class="text-[11px] text-n-slate-11">{{
          t('CALENDARIO.WAITLIST.NOTES.LABEL')
        }}</label>
        <div v-if="waitlistNotes.length" class="flex flex-wrap gap-1">
          <span
            v-for="note in waitlistNotes"
            :key="note.id"
            class="flex items-center gap-1 rounded-none border border-n-amber-6 bg-n-amber-3 text-n-amber-11 px-1.5 py-0.5"
          >
            <span class="truncate max-w-[220px]" :title="note.body">{{
              note.body
            }}</span>
            <button
              type="button"
              class="i-lucide-x size-3 shrink-0 hover:text-n-ruby-9"
              @click="removeNote(note.id)"
            />
          </span>
        </div>
        <div class="flex items-center gap-1">
          <input
            v-model="newNoteBody"
            :placeholder="t('CALENDARIO.WAITLIST.NOTES.PLACEHOLDER')"
            class="flex-1 min-w-0 h-6 rounded-none border border-n-slate-5 bg-n-solid-1 px-1.5 text-xs"
            @keyup.enter="addNote"
          />
          <button
            type="button"
            class="rounded-none h-6 px-2 border border-n-slate-5 bg-n-brand text-white font-medium hover:brightness-110 shrink-0 disabled:opacity-60"
            :disabled="!newNoteBody.trim() || notesUiFlags.isCreating"
            @click="addNote"
          >
            {{ t('CALENDARIO.WAITLIST.NOTES.ADD_BUTTON') }}
          </button>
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
            v-for="entry in entries"
            :key="entry.id"
            :class="[GRID_FONT_CLASS]"
            class="border-b border-n-slate-5 px-1.5 py-1 text-xs text-n-slate-12 hover:bg-n-slate-2"
          >
            <!-- Linea 1: nombre + dias esperando + acciones -->
            <div class="flex items-center gap-1.5">
              <span
                :title="entry.contact_name"
                class="font-bold truncate flex-1 min-w-0"
              >
                {{ entry.contact_name }}
              </span>
              <span
                v-if="entry.origin === 'cancellation'"
                class="font-semibold text-n-amber-11 shrink-0"
                >{{ t('CALENDARIO.WAITLIST.ORIGIN_CANCELLATION_BADGE') }}</span
              >
              <span
                v-tooltip.top="daysWaitingLabel(entry)"
                class="text-n-slate-10 tabular-nums shrink-0"
              >
                {{
                  t('CALENDARIO.WAITLIST.DAYS_WAITING_SHORT', {
                    count: daysWaiting(entry),
                  })
                }}
              </span>
              <button
                type="button"
                class="i-lucide-pencil size-3 text-n-slate-10 hover:text-n-slate-12 shrink-0"
                @click="openEditForm(entry)"
              />
              <button
                type="button"
                class="i-lucide-x size-3 text-n-slate-10 hover:text-n-ruby-9 shrink-0"
                @click="confirmRemove(entry)"
              />
            </div>

            <!-- Linea 2: telefono, entidad, servicio, profesional -->
            <div class="flex items-center gap-1 text-n-slate-11 truncate">
              <span v-if="entry.contact_phone_number" class="shrink-0">{{
                entry.contact_phone_number
              }}</span>
              <span class="shrink-0">·</span>
              <span
                class="shrink-0"
                :class="!entry.contact_payer_name ? 'text-n-ruby-11' : ''"
                >{{
                  entry.contact_payer_name || t('CALENDARIO.WAITLIST.NO_PAYER')
                }}</span
              >
              <span class="shrink-0">·</span>
              <span class="truncate">{{ entry.service_name }}</span>
              <span class="shrink-0">·</span>
              <span v-if="entry.professional_name" class="truncate">{{
                entry.professional_name
              }}</span>
              <span v-else class="truncate text-n-blue-text">{{
                t('CALENDARIO.WAITLIST.SPECIALTY_ANY', {
                  name: entry.specialty_name,
                })
              }}</span>
            </div>

            <!-- Linea 3 (si hay notas): notas + boton de agendar -->
            <div class="flex items-center gap-2 mt-0.5">
              <span
                v-if="entry.notes"
                :title="entry.notes"
                class="text-n-slate-10 truncate flex-1 min-w-0"
              >
                {{ entry.notes }}
              </span>
              <span v-else class="flex-1" />
              <button
                type="button"
                class="rounded-none h-6 px-2 border border-n-slate-5 bg-n-brand text-white font-medium hover:brightness-110 shrink-0"
                @click="book(entry)"
              >
                {{ t('CALENDARIO.WAITLIST.BOOK_BUTTON') }}
              </button>
            </div>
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

        <!-- Pedido explicito del usuario: "debería que todo aparezca en
        gris clarito... hasta que evidentemente le cree el paciente" -- este
        sub-formulario tiene su PROPIO boton de guardar ("Crear contacto",
        que guarda al PACIENTE), distinto del boton final del modal
        ("Agregar a la lista", que guarda la ENTRADA). En la practica el
        personal confundia uno con el otro y saltaba directo al final sin
        completar este paso -- se resalta con un borde de color mientras
        sigue pendiente, para que sea obvio que hay que terminarlo primero. -->
        <div
          v-if="showCreateContactForm"
          class="flex flex-col gap-3 rounded-lg border-2 border-n-amber-7 bg-n-amber-2 p-3"
        >
          <p class="text-xs font-medium text-n-amber-11">
            {{ t('CALENDARIO.APPOINTMENTS.FORM.CREATE_CONTACT_TITLE') }}
          </p>
          <ContactsForm
            ref="createContactFormRef"
            is-new-contact
            require-phone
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

        <!-- Una vez hay un contacto elegido/creado, se puede confirmar o
        editar sus datos (documento, telefonos, EPS) aqui mismo -- pedido
        explicito del usuario: "si el cliente ya lo seleccionó, debería
        darme la posibilidad de editarlo". Mismo patron que
        AppointmentFormContent.vue. -->
        <div
          v-if="selectedContact && selectedContact.id && !showCreateContactForm"
          class="flex flex-col gap-2 rounded-lg border border-n-weak p-3"
        >
          <ContactForm
            v-if="isEditingContact"
            :contact="selectedContact"
            :in-progress="contactUiFlags.isUpdating"
            :on-submit="onContactFormSubmit"
            @success="isEditingContact = false"
            @cancel="isEditingContact = false"
          />
          <div v-else class="flex items-start justify-between gap-2">
            <div class="flex flex-col gap-0.5 text-xs text-n-slate-11">
              <span v-if="selectedContact.identifier">{{
                selectedContact.identifier
              }}</span>
              <span v-if="selectedContact.phone_number">{{
                selectedContact.phone_number
              }}</span>
              <span v-if="selectedContact.payer_name">{{
                selectedContact.payer_name
              }}</span>
            </div>
            <Button
              faded
              slate
              size="sm"
              icon="i-woot-edit-pen"
              type="button"
              @click="isEditingContact = true"
            />
          </div>
        </div>

        <div
          class="flex flex-col gap-2 transition-opacity"
          :class="{ 'opacity-40 pointer-events-none': contactStepPending }"
        >
          <label class="text-xs text-n-slate-11">{{
            t('CALENDARIO.WAITLIST.ADD_FORM.SERVICE_LABEL')
          }}</label>
          <Select v-model="newEntryServiceId" :options="serviceOptions" />

          <!-- Alterna profesional/especialidad -- pedido explicito: pacientes
        de primera vez que no les importa con cual doctor de la especialidad
        los atiendan. Nunca ambos a la vez. -->
          <div class="flex items-center gap-1">
            <button
              type="button"
              class="flex-1 h-7 rounded-lg text-xs font-medium border"
              :class="
                assigneeMode === 'professional'
                  ? 'bg-n-brand text-white border-n-brand'
                  : 'bg-transparent text-n-slate-11 border-n-weak'
              "
              @click="assigneeMode = 'professional'"
            >
              {{ t('CALENDARIO.WAITLIST.ADD_FORM.PROFESSIONAL_LABEL') }}
            </button>
            <button
              type="button"
              class="flex-1 h-7 rounded-lg text-xs font-medium border"
              :class="
                assigneeMode === 'specialty'
                  ? 'bg-n-brand text-white border-n-brand'
                  : 'bg-transparent text-n-slate-11 border-n-weak'
              "
              @click="assigneeMode = 'specialty'"
            >
              {{ t('CALENDARIO.WAITLIST.ADD_FORM.SPECIALTY_LABEL') }}
            </button>
          </div>
          <Select
            v-if="assigneeMode === 'professional'"
            v-model="newEntryProfessionalId"
            :options="professionalOptions"
          />
          <Select
            v-else
            v-model="newEntrySpecialtyId"
            :options="specialtyOptions"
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

          <!-- Opcional: a veces se agrega a alguien a la lista de espera para
        agendarle cita de inmediato despues -- pedido explicito del usuario.
        Solo aplica al crear (el mensaje se manda una sola vez, al crear la
        entrada; editar nunca reenvia nada). -->
          <label
            v-if="!editingEntryId"
            class="flex items-center gap-2 text-xs text-n-slate-11"
          >
            <input v-model="sendConfirmationMessage" type="checkbox" />
            {{ t('CALENDARIO.WAITLIST.ADD_FORM.SEND_CONFIRMATION_LABEL') }}
          </label>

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
