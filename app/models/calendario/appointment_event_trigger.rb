# Una sola tabla para los 3 tipos de disparador (ver addendum del
# 2026-10-29 al eng-review de Calendario) en vez de 3 mecanismos ad-hoc --
# asi el runner y el job de antes-de-la-cita no tienen que saber de donde
# vino el disparador, solo de su trigger_kind.
# == Schema Information
#
# Table name: calendario_appointment_event_triggers
#
#  id                   :bigint           not null, primary key
#  active               :boolean          default(TRUE), not null
#  message_template_key :string
#  offset_minutes       :integer
#  payer_kinds          :string           default([]), not null, is an Array
#  service_ids          :bigint           default([]), not null, is an Array
#  target_status        :string
#  template_params      :jsonb            not null
#  test_mode            :boolean          default(FALSE), not null
#  trigger_kind         :string           not null
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  account_id           :bigint           not null
#  inbox_id             :bigint           not null
#
# Indexes
#
#  index_calendario_appointment_event_triggers_on_account_id   (account_id)
#  index_calendario_appointment_event_triggers_on_inbox_id     (inbox_id)
#  index_calendario_appointment_event_triggers_on_service_ids  (service_ids) USING gin
#  index_calendario_triggers_on_account_and_kind               (account_id,trigger_kind)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id) ON DELETE => cascade
#  fk_rails_...  (inbox_id => inboxes.id) ON DELETE => cascade
#
class Calendario::AppointmentEventTrigger < ApplicationRecord
  self.table_name = 'calendario_appointment_event_triggers'

  # on_waitlist_entry_create: unico kind que NO corre contra una
  # Calendario::Appointment -- corre contra una Calendario::WaitlistEntry
  # (ver Calendario::WaitlistEntryTriggerRunner, disparado desde
  # WaitlistEntry#after_create). Vive en la misma tabla/UI de "Cuando se
  # envia" en vez de un mecanismo aparte -- pedido explicito del usuario.
  TRIGGER_KINDS = %w[on_create on_status_change before_start on_reschedule on_waitlist_entry_create].freeze
  TARGET_STATUSES = %w[pending confirmed attended no_show cancelled].freeze

  belongs_to :account
  belongs_to :inbox
  has_many :firings, class_name: 'Calendario::AppointmentTriggerFiring', foreign_key: :trigger_id,
                     inverse_of: :trigger, dependent: :destroy

  validates :trigger_kind, inclusion: { in: TRIGGER_KINDS }
  validates :target_status, presence: true, inclusion: { in: TARGET_STATUSES }, if: :on_status_change?
  # before_start: target_status OPCIONAL -- pedido explicito del usuario
  # (2026-11-30): permite crear dos disparadores "antes de la cita" al mismo
  # offset_minutes, uno dirigido a 'pending' (el que pide confirmar, con
  # botones) y otro a 'confirmed' (un aviso sin pedir nada, solo "habla con
  # recepcion" si hace falta) -- sin esto, antes solo existia la distincion
  # implicita de antes via bot_session.interactive? (ver antes_de_la_cita_still_applies?
  # en Calendario::AppointmentTriggerRunner), que no permite dos plantillas
  # DISTINTAS para el mismo offset segun el estado real de la cita.
  validates :target_status, inclusion: { in: TARGET_STATUSES }, allow_blank: true, if: :before_start?
  validates :target_status, absence: true, if: -> { on_create? || on_reschedule? || on_waitlist_entry_create? }
  validates :offset_minutes, presence: true, numericality: { greater_than: 0 }, if: :before_start?
  # Para on_status_change: minutos DESPUES del cambio de estado antes de
  # mandar el mensaje (ej. "atendida" o "no_show" un rato despues, no al
  # instante) -- pedido explicito del usuario. En blanco = 0 = instantaneo.
  validates :offset_minutes, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true, if: :on_status_change?
  # on_reschedule y on_waitlist_entry_create siempre son instantaneos --
  # avisar unos minutos despues no tiene el mismo sentido que demorar un
  # cambio de estado, asi que no se expone un delay configurable para
  # ninguno de los dos.
  validates :offset_minutes, absence: true, if: -> { on_create? || on_reschedule? || on_waitlist_entry_create? }
  validate :inbox_belongs_to_account
  validate :services_belong_to_account
  validate :payer_kinds_are_valid

  scope :active, -> { where(active: true) }
  scope :for_kind, ->(kind) { where(trigger_kind: kind) }

  def on_create?
    trigger_kind == 'on_create'
  end

  def on_status_change?
    trigger_kind == 'on_status_change'
  end

  def before_start?
    trigger_kind == 'before_start'
  end

  def on_reschedule?
    trigger_kind == 'on_reschedule'
  end

  def on_waitlist_entry_create?
    trigger_kind == 'on_waitlist_entry_create'
  end

  # En blanco (nil) para on_status_change = 0 = instantaneo.
  def delay_minutes
    offset_minutes.to_i
  end

  # service_ids/payer_kinds vacios = aplica a todos los servicios/tipos de
  # pagador de la cuenta -- mismo convenio que el service_id nulo anterior.
  def applies_to?(appointment)
    (service_ids.blank? || service_ids.include?(appointment.service_id)) &&
      (payer_kinds.blank? || payer_kinds.include?(appointment.effective_payer&.kind))
  end

  # Equivalente de #applies_to? para Calendario::WaitlistEntry -- no hay
  # payer_id propio de la entrada (a diferencia de Appointment#effective_payer),
  # el filtro de pagador siempre compara contra la afiliacion general del
  # contacto.
  def applies_to_waitlist_entry?(waitlist_entry)
    (service_ids.blank? || service_ids.include?(waitlist_entry.service_id)) &&
      (payer_kinds.blank? || payer_kinds.include?(waitlist_entry.contact&.payer&.kind))
  end

  def services
    Calendario::Service.where(id: service_ids)
  end

  # Si el disparador referencia una key de Calendario::MessageTemplate,
  # sustituye el body libre de template_params por el de la version activa
  # de esa key (ver Calendario::MessageTemplate.active_body) -- asi activar
  # una nueva version en la biblioteca cambia el mensaje real sin tocar este
  # registro. Solo aplica al body de texto libre (processed_params.body,
  # usado en test_mode y en la nota de preview); las plantillas reales
  # aprobadas por Meta/Twilio siguen viniendo del catalogo de esos
  # proveedores, no de aqui.
  def effective_template_params
    return template_params if message_template_key.blank?

    library_body = Calendario::MessageTemplate.active_body(account, message_template_key)
    return template_params if library_body.blank?

    template_params.deep_merge('processed_params' => { 'body' => library_body })
  end

  private

  def inbox_belongs_to_account
    return if inbox.blank? || inbox.account_id == account_id

    errors.add(:inbox, :invalid)
  end

  def services_belong_to_account
    return if service_ids.blank?

    valid_count = account.calendario_services.where(id: service_ids).count
    return if valid_count == service_ids.uniq.size

    errors.add(:service_ids, :invalid)
  end

  def payer_kinds_are_valid
    return if payer_kinds.blank?
    return if (payer_kinds - Calendario::Payer.kinds.keys).empty?

    errors.add(:payer_kinds, :invalid)
  end
end
