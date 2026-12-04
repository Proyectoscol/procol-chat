# == Schema Information
#
# Table name: mazda_report_snapshots
#
#  id              :bigint           not null, primary key
#  dimensions      :jsonb            not null
#  metric          :string           not null
#  range_end       :date
#  range_start     :date
#  report_key      :string           not null
#  run_at          :datetime         not null
#  value           :decimal(14, 3)   not null
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  account_id      :bigint           not null
#  import_batch_id :bigint
#
# Indexes
#
#  idx_on_account_id_report_key_run_at_9be47e238f   (account_id,report_key,run_at)
#  index_mazda_report_snapshots_on_account_id       (account_id)
#  index_mazda_report_snapshots_on_dimensions       (dimensions) USING gin
#  index_mazda_report_snapshots_on_import_batch_id  (import_batch_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id) ON DELETE => cascade
#  fk_rails_...  (import_batch_id => mazda_import_batches.id) ON DELETE => nullify
#
# `dimensions` es un hash arbitrario por informe (ej. {"asesor" => "Juan
# Pérez", "linea" => "CX-30", "etapa" => "Cotización"}) — cada report_key
# define sus propias claves de dimensión, ver report_registry.py del lado
# del programa de escritorio para la fuente de verdad de qué dimensiones
# trae cada informe.
class MazdaReportSnapshot < ApplicationRecord
  belongs_to :account
  belongs_to :import_batch, class_name: 'MazdaImportBatch', optional: true

  validates :report_key, presence: true
  validates :run_at, presence: true
  validates :metric, presence: true
  validates :value, presence: true

  # Snapshot vigente de una métrica: la corrida más reciente que la trae,
  # respetando las mismas dimensiones. No asume que exista una fila por día
  # (una corrida se puede saltar un fin de semana sin romper nada).
  #
  # La subconsulta reutiliza `base` (la relación ya recibida, con cualquier
  # scope previo ya aplicado — ej. account.mazda_report_snapshots) en vez de
  # una query nueva sin scope. Si no, en una instancia con más de una cuenta
  # la fila "más reciente" global podría pertenecer a OTRA cuenta, y el
  # filtro de cuenta de afuera la descartaría devolviendo cero filas en vez
  # de la fila correcta de esta cuenta.
  scope :latest_per_dimension, lambda { |report_key|
    base = where(report_key: report_key)
    base.where(id: base.select('DISTINCT ON (dimensions, metric) id').order(:dimensions, :metric, run_at: :desc))
  }
end
