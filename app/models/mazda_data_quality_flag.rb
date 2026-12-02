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
