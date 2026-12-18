# == Schema Information
#
# Table name: mazda_import_batches
#
#  id                :bigint           not null, primary key
#  error_detail      :text
#  file_type         :string           not null
#  original_filename :string           not null
#  row_count         :integer          default(0), not null
#  rows_inserted     :integer          default(0), not null
#  rows_skipped      :integer          default(0), not null
#  rows_updated      :integer          default(0), not null
#  status            :string           default("processing"), not null
#  uploaded_at       :datetime         not null
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#  account_id        :bigint           not null
#  uploaded_by_id    :bigint
#
# Indexes
#
#  index_mazda_import_batches_on_account_id                (account_id)
#  index_mazda_import_batches_on_account_id_and_file_type  (account_id,file_type)
#  index_mazda_import_batches_on_uploaded_by_id            (uploaded_by_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id) ON DELETE => cascade
#  fk_rails_...  (uploaded_by_id => users.id) ON DELETE => nullify
#
class MazdaImportBatch < ApplicationRecord
  FILE_TYPES = %w[pedidos completitud facturas leads].freeze
  STATUSES = %w[processing done failed].freeze

  belongs_to :account
  belongs_to :uploaded_by, class_name: 'User', optional: true
  # foreign_key explícito: los 4 modelos asocian con `belongs_to :import_batch`
  # (columna import_batch_id), no con el nombre de esta clase — sin esto,
  # Rails infiere "mazda_import_batch_id" (no existe) y dependent: :nullify
  # revienta con PG::UndefinedColumn en cuanto se destruye un batch.
  has_many :mazda_orders, foreign_key: :import_batch_id, dependent: :nullify, inverse_of: :import_batch
  has_many :mazda_opportunities, foreign_key: :import_batch_id, dependent: :nullify, inverse_of: :import_batch
  has_many :mazda_invoices, foreign_key: :import_batch_id, dependent: :nullify, inverse_of: :import_batch
  has_many :mazda_leads, foreign_key: :import_batch_id, dependent: :nullify, inverse_of: :import_batch
  has_many :mazda_data_quality_flags, foreign_key: :import_batch_id, dependent: :nullify, inverse_of: :import_batch

  has_one_attached :source_file

  validates :file_type, inclusion: { in: FILE_TYPES }
  validates :status, inclusion: { in: STATUSES }
  validates :original_filename, presence: true

  after_create_commit :enqueue_processing

  private

  def enqueue_processing
    Mazda::ProcessImportBatchJob.set(wait: 5.seconds).perform_later(self)
  end
end
