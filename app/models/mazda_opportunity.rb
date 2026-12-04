# == Schema Information
#
# Table name: mazda_opportunities
#
#  id                           :bigint           not null, primary key
#  account_completeness_pct     :integer
#  account_created_at           :date
#  account_name                 :string
#  advisor_name                 :string
#  advisor_name_normalized      :string
#  branch                       :string
#  city                         :string
#  close_date                   :date
#  created_at_sf                :date
#  dealer_code                  :string
#  marital_status               :string
#  monthly_income               :string
#  occupation                   :string
#  opportunity_completeness_pct :decimal(7, 3)
#  opportunity_name             :string
#  opportunity_type             :string
#  product_line                 :string
#  quoting_other_brand          :string
#  raw_payload                  :jsonb            not null
#  source                       :string
#  stage                        :string
#  temperature                  :string
#  vehicle_use                  :string
#  who_uses_vehicle             :string
#  created_at                   :datetime         not null
#  updated_at                   :datetime         not null
#  account_id                   :bigint           not null
#  import_batch_id              :bigint
#  salesforce_id                :string           not null
#
# Indexes
#
#  index_mazda_opportunities_on_account_id                    (account_id)
#  index_mazda_opportunities_on_account_id_and_salesforce_id  (account_id,salesforce_id) UNIQUE
#  index_mazda_opportunities_on_advisor_name_normalized       (advisor_name_normalized)
#  index_mazda_opportunities_on_city                          (city)
#  index_mazda_opportunities_on_import_batch_id               (import_batch_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id) ON DELETE => cascade
#  fk_rails_...  (import_batch_id => mazda_import_batches.id) ON DELETE => nullify
#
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
