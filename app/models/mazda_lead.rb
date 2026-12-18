# == Schema Information
#
# Table name: mazda_leads
#
#  id                         :bigint           not null, primary key
#  account_name               :string
#  advisor_name               :string
#  advisor_name_normalized    :string
#  authorizes_data_use        :string
#  branch                     :string
#  brand_relationship         :string
#  campaign                   :string
#  created_at_sf              :datetime
#  creation_month             :date
#  dealer                     :string
#  dealer_time_management     :string
#  effective_sale             :boolean          default(FALSE), not null
#  has_vehicle                :string
#  last_followup_at           :datetime
#  loss_reason                :text
#  managed_directly_by_dealer :string
#  model_fill_pct             :decimal(7, 3)
#  models_of_interest         :string
#  origin                     :string
#  proactive_contact_campaign :string
#  raw_payload                :jsonb            not null
#  source                     :string
#  status                     :string
#  sub_origin                 :string
#  temperature                :string
#  time_to_first_contact_min  :decimal(10, 2)
#  who_uses_vehicle           :string
#  won_leads_count            :integer
#  created_at                 :datetime         not null
#  updated_at                 :datetime         not null
#  account_id                 :bigint           not null
#  import_batch_id            :bigint
#  salesforce_id              :string           not null
#
# Indexes
#
#  index_mazda_leads_on_account_id                    (account_id)
#  index_mazda_leads_on_account_id_and_salesforce_id  (account_id,salesforce_id) UNIQUE
#  index_mazda_leads_on_advisor_name_normalized       (advisor_name_normalized)
#  index_mazda_leads_on_creation_month                (creation_month)
#  index_mazda_leads_on_import_batch_id               (import_batch_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id) ON DELETE => cascade
#  fk_rails_...  (import_batch_id => mazda_import_batches.id) ON DELETE => nullify
#
class MazdaLead < ApplicationRecord
  include MazdaAdvisorNameNormalizable

  belongs_to :account
  belongs_to :import_batch, class_name: 'MazdaImportBatch', optional: true

  validates :salesforce_id, presence: true, uniqueness: { scope: :account_id }
end
