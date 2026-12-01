// Los 5 valores de Calendario::Payer#kind -- lista unica compartida (antes
// duplicada en OpenAgendaPanel.vue y AppointmentEventTriggerFormModal.vue)
// para no desincronizarla si algun dia cambia el enum del backend.
export const PAYER_KINDS = [
  'particular',
  'eps',
  'plan_complementario',
  'prepagada',
  'poliza',
];

export const payerKindOptions = t =>
  PAYER_KINDS.map(kind => ({
    value: kind,
    label: t(`CALENDARIO.PAYERS.KIND_VALUES.${kind.toUpperCase()}`),
  }));
