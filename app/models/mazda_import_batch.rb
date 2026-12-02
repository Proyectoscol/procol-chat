class MazdaImportBatch < ApplicationRecord
  FILE_TYPES = %w[pedidos completitud].freeze
  STATUSES = %w[processing done failed].freeze

  belongs_to :account
  belongs_to :uploaded_by, class_name: 'User', optional: true
  has_many :mazda_orders, dependent: :nullify
  has_many :mazda_opportunities, dependent: :nullify
  has_many :mazda_data_quality_flags, dependent: :nullify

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
