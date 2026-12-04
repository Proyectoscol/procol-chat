# == Schema Information
#
# Table name: mazda_data_quality_flags
#
#  id              :bigint           not null, primary key
#  description     :text
#  detected_at     :datetime         not null
#  flag_type       :string           not null
#  resolution_note :text
#  reviewed_at     :datetime
#  severity        :string           default("warning"), not null
#  source_table    :string
#  status          :string           default("pending"), not null
#  subject         :string
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  account_id      :bigint           not null
#  import_batch_id :bigint
#  reviewed_by_id  :bigint
#  source_id       :string
#
# Indexes
#
#  index_mazda_data_quality_flags_on_account_id             (account_id)
#  index_mazda_data_quality_flags_on_account_id_and_status  (account_id,status)
#  index_mazda_data_quality_flags_on_flag_type_and_subject  (flag_type,subject)
#  index_mazda_data_quality_flags_on_import_batch_id        (import_batch_id)
#  index_mazda_data_quality_flags_on_reviewed_by_id         (reviewed_by_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id) ON DELETE => cascade
#  fk_rails_...  (import_batch_id => mazda_import_batches.id) ON DELETE => nullify
#  fk_rails_...  (reviewed_by_id => users.id) ON DELETE => nullify
#
class MazdaDataQualityFlag < ApplicationRecord
  SEVERITIES = %w[info warning critical].freeze
  STATUSES = %w[pending reviewed dismissed].freeze

  belongs_to :account
  belongs_to :import_batch, class_name: 'MazdaImportBatch', optional: true
  belongs_to :reviewed_by, class_name: 'User', optional: true

  validates :flag_type, presence: true
  validates :severity, inclusion: { in: SEVERITIES }
  validates :status, inclusion: { in: STATUSES }

  scope :pending, -> { where(status: 'pending') }

  # Excepciones conocidas que no deben seguir alertando en cada carga, pero
  # permanecen visibles con su resolución (ver SPEC.md, sección "Auditoría
  # del cruce pedidos ↔ asesor").
  KNOWN_EXCEPTIONS = {
    'advisor_sin_oportunidades' => {
      'Cesar Augusto Medina' => 'Es el gerente de la sucursal, no vende directamente. No es un error de datos.'
    }.freeze
  }.freeze

  def self.known_resolution_for(flag_type, subject)
    KNOWN_EXCEPTIONS.dig(flag_type, subject)
  end
end
