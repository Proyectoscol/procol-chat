# Un solo registro por cuenta -- a diferencia de Calendario::AppointmentEventTrigger
# (varios, uno por combinacion de evento/servicio/pagador), esta es la
# confirmacion GLOBAL que se manda por WhatsApp al ingresar a la lista de
# espera (ver checklist "enviar confirmacion al ingresar a la lista").
# test_mode: TRUE por defecto -- mismo criterio que AppointmentEventTrigger,
# nunca sale un mensaje real hasta que un admin lo desactive a mano despues
# de revisar las notas privadas de prueba (ver Calendario::WaitlistConfirmationSender).
# == Schema Information
#
# Table name: calendario_waitlist_confirmation_settings
#
#  id               :bigint           not null, primary key
#  active           :boolean          default(TRUE), not null
#  content_sid      :string
#  friendly_name    :string
#  test_mode        :boolean          default(TRUE), not null
#  variable_mapping :jsonb            not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  account_id       :bigint           not null
#  inbox_id         :bigint           not null
#
class Calendario::WaitlistConfirmationSetting < ApplicationRecord
  self.table_name = 'calendario_waitlist_confirmation_settings'

  belongs_to :account
  belongs_to :inbox

  validate :inbox_belongs_to_account

  scope :active, -> { where(active: true) }

  private

  def inbox_belongs_to_account
    return if inbox.blank?
    return if inbox.account_id == account_id

    errors.add(:inbox, :invalid)
  end
end
