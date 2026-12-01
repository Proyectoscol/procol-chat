# Notas generales de la lista de espera -- pedido explicito del usuario
# (2026-11-30): avisos cortos tipo tag/chip, visibles sin importar que
# profesional/especialidad este activo (ej. "No debemos agendar nueva EPS
# porque esta suspendida"), con agregar/eliminar simple (sin edicion
# in-place: si cambia el texto, se borra y se crea una nota nueva). Globales
# por cuenta, nunca atadas a un profesional/especialidad puntual.
# == Schema Information
#
# Table name: calendario_waitlist_notes
#
#  id         :bigint           not null, primary key
#  body       :string           not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  account_id :bigint           not null
#
# Indexes
#
#  index_calendario_waitlist_notes_on_account_id  (account_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id) ON DELETE => cascade
#
class Calendario::WaitlistNote < ApplicationRecord
  self.table_name = 'calendario_waitlist_notes'

  belongs_to :account

  validates :body, presence: true

  scope :ordered, -> { order(created_at: :desc) }
end
