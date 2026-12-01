# Contacto esperando cupo para un profesional/servicio, sin fecha asignada
# todavia -- existe antes de que el doctor abra agenda. Se cumple (fulfilled)
# cuando se le crea una cita, o se reactiva (vuelve a pending) si esa cita se
# cancela de forma temporal (ver Calendario::WaitlistFulfillmentService).
# == Schema Information
#
# Table name: calendario_waitlist_entries
#
#  id                          :bigint           not null, primary key
#  notes                       :text
#  origin                      :integer          default("manual"), not null
#  status                      :integer          default("pending"), not null
#  created_at                  :datetime         not null
#  updated_at                  :datetime         not null
#  account_id                  :bigint           not null
#  contact_id                  :bigint           not null
#  fulfilled_by_appointment_id :bigint
#  professional_id             :bigint
#  service_id                  :bigint           not null
#  specialty_id                :bigint
#
# Indexes
#
#  idx_on_fulfilled_by_appointment_id_b9a15a3357             (fulfilled_by_appointment_id)
#  index_calendario_waitlist_entries_on_account_id           (account_id)
#  index_calendario_waitlist_entries_on_contact_id           (contact_id)
#  index_calendario_waitlist_entries_on_professional_id      (professional_id)
#  index_calendario_waitlist_entries_on_professional_status  (professional_id,status)
#  index_calendario_waitlist_entries_on_service_id           (service_id)
#  index_calendario_waitlist_entries_on_specialty_id         (specialty_id)
#  index_calendario_waitlist_entries_on_specialty_status     (specialty_id,status)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id) ON DELETE => cascade
#  fk_rails_...  (contact_id => contacts.id) ON DELETE => cascade
#  fk_rails_...  (fulfilled_by_appointment_id => calendario_appointments.id) ON DELETE => nullify
#  fk_rails_...  (professional_id => calendario_professionals.id) ON DELETE => cascade
#  fk_rails_...  (service_id => calendario_services.id) ON DELETE => cascade
#  fk_rails_...  (specialty_id => calendario_specialties.id) ON DELETE => cascade
#
class Calendario::WaitlistEntry < ApplicationRecord
  self.table_name = 'calendario_waitlist_entries'

  enum :status, { pending: 0, fulfilled: 1, cancelled: 2 }
  enum :origin, { manual: 0, cancellation: 1 }

  belongs_to :account
  belongs_to :contact
  # Pedido explicito del usuario (2026-11-30): una entrada puede esperar por
  # UN profesional puntual (como antes) O por CUALQUIERA de una especialidad
  # (ej. paciente de primera vez a quien no le importa el doctor) -- nunca
  # ambos a la vez (ver #exactly_one_of_professional_or_specialty). Al
  # agendar, la cita real siempre termina atada a UN profesional concreto;
  # la especialidad solo decide en que listas de espera aparece mientras
  # sigue pendiente.
  belongs_to :professional, class_name: 'Calendario::Professional', optional: true
  belongs_to :specialty, class_name: 'Calendario::Specialty', optional: true
  belongs_to :service, class_name: 'Calendario::Service'
  belongs_to :fulfilled_by_appointment, class_name: 'Calendario::Appointment', optional: true

  validate :professional_belongs_to_account
  validate :specialty_belongs_to_account
  validate :contact_belongs_to_account
  validate :exactly_one_of_professional_or_specialty
  # Pedido explicito del usuario: sin telefono no hay como avisarle al
  # paciente cuando se libere un cupo. Solo al crear (on: :create) -- no
  # retroactivo, para no romper la edicion de entradas ya existentes de
  # contactos que entraron a la lista antes de esta regla.
  validate :contact_has_phone_number, on: :create

  # Pedido explicito del usuario: a veces se agrega a alguien a la lista de
  # espera para agendarle cita de inmediato despues (ej. recepcion ya tiene
  # un cupo real en mente) -- en ese caso el mensaje "quedaste en lista de
  # espera" no aplica, se le va a avisar de la cita, no de la espera.
  # Opcional por fila (nunca se guarda en la BD, solo en memoria del objeto
  # igual que Appointment#historical_import).
  attr_accessor :skip_notification

  after_create :send_confirmation_message

  scope :for_professional, ->(professional_id) { where(professional_id: professional_id) }
  scope :for_specialty, ->(specialty_id) { where(specialty_id: specialty_id) }

  # Advertencia, no bloqueo duro -- mismo criterio que Calendario::OpenDay#duplicate?:
  # recepcion puede confirmar a sabiendas (ej. el paciente de verdad quiere
  # dos cupos distintos). Solo compara contra PENDING -- una entrada vieja ya
  # fulfilled/cancelled no es un duplicado real, es historial (ese caso
  # distinto ya lo cubre el endpoint check_duplicate para la alerta
  # informativa "ya estuvo antes").
  def duplicate_pending?
    return false if contact_id.blank? || service_id.blank?
    return false if professional_id.blank? && specialty_id.blank?

    scope = self.class.where(contact_id: contact_id, service_id: service_id, status: :pending).where.not(id: id)
    scope = professional_id.present? ? scope.where(professional_id: professional_id) : scope.where(specialty_id: specialty_id)
    scope.exists?
  end

  private

  def professional_belongs_to_account
    return if professional.blank?
    return if professional.account_id == account_id

    errors.add(:professional, :invalid)
  end

  def specialty_belongs_to_account
    return if specialty.blank?
    return if specialty.account_id == account_id

    errors.add(:specialty, :invalid)
  end

  def exactly_one_of_professional_or_specialty
    return if professional_id.present? ^ specialty_id.present?

    errors.add(:base, 'Debe elegir un profesional o una especialidad, no ambos ni ninguno')
  end

  def contact_belongs_to_account
    return if contact.blank?
    return if contact.account_id == account_id

    errors.add(:contact, :invalid)
  end

  def contact_has_phone_number
    return if contact.blank? || contact.phone_number.present?

    errors.add(:contact, 'debe tener un número de teléfono para poder ingresar a la lista de espera')
  end

  # Nunca debe impedir que la entrada se cree -- un fallo de envio (o que
  # nadie haya configurado todavia un disparador "Al ingresar a lista de
  # espera" en Ajustes -> Mensajeria -> Notificaciones) es un problema de
  # mensajeria, no de la lista de espera en si. Varios disparadores de este
  # kind pueden aplicar a la vez (ej. uno general + uno especifico de un
  # servicio) -- cada uno corre independiente, uno fallando no afecta a los
  # demas.
  def send_confirmation_message
    return if skip_notification

    triggers = account.calendario_appointment_event_triggers.active.for_kind('on_waitlist_entry_create')
                      .select { |trigger| trigger.applies_to_waitlist_entry?(self) }
    triggers.each { |trigger| run_confirmation_trigger(trigger) }
  end

  def run_confirmation_trigger(trigger)
    Calendario::WaitlistEntryTriggerRunner.new(trigger: trigger, waitlist_entry: self).perform
  rescue StandardError => e
    ChatwootExceptionTracker.new(e, account: account).capture_exception
  end
end
