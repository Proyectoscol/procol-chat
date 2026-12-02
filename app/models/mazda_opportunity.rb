class MazdaOpportunity < ApplicationRecord
  include MazdaAdvisorNameNormalizable

  belongs_to :account
  belongs_to :import_batch, class_name: 'MazdaImportBatch', optional: true

  validates :salesforce_id, presence: true, uniqueness: { scope: :account_id }

  scope :in_range, ->(from, to) { where(created_at_sf: from..to) }

  # Un pedido con este opportunity_salesforce_id existe, es decir la
  # oportunidad terminó en pedido (ver "Tasa de cierre" en SPEC.md).
  def won?
    account.mazda_orders.exists?(opportunity_salesforce_id: salesforce_id)
  end
end
