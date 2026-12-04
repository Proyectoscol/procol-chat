# == Schema Information
#
# Table name: mazda_client_logs
#
#  id         :bigint           not null, primary key
#  content    :text             not null
#  source     :string
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  account_id :bigint           not null
#
# Indexes
#
#  index_mazda_client_logs_on_account_id                 (account_id)
#  index_mazda_client_logs_on_account_id_and_created_at  (account_id,created_at)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id) ON DELETE => cascade
#
# Diagnóstico remoto del programa de escritorio (Mazda Sync): cuando una
# corrida falla en el computador de la clienta, el programa manda su
# log.txt completo aquí (best-effort, sin bloquear al usuario si el envío
# también falla) para que se pueda revisar sin pedirle el archivo a mano.
class MazdaClientLog < ApplicationRecord
  belongs_to :account

  validates :content, presence: true
end
