# Ajustar esta lista cuando se confirme el flujo completo de estados de pedido en Salesforce.
# == Schema Information
#
# Table name: mazda_orders
#
#  id                        :bigint           not null, primary key
#  account_name              :string
#  advisor_name              :string
#  advisor_name_normalized   :string
#  bank                      :string
#  branch                    :string
#  campaign_origin           :string
#  city                      :string
#  closing_date              :datetime
#  color                     :string
#  commercial_actions        :string
#  credit_approved           :string
#  dealer                    :string
#  delivery_date             :date
#  delivery_duration         :string
#  delivery_video_sent       :boolean
#  discount_pct              :decimal(7, 3)
#  line                      :string
#  list_price                :decimal(14, 2)
#  model_year                :integer
#  option                    :string
#  order_date                :date
#  order_number              :string
#  policy_insurer            :string
#  policy_registered         :boolean
#  product_name              :string
#  raw_payload               :jsonb            not null
#  registration_status       :string
#  soat_insurer              :string
#  status                    :string
#  total_price               :decimal(14, 2)
#  trade_in                  :string
#  unit_price                :decimal(14, 2)
#  version_code              :string
#  created_at                :datetime         not null
#  updated_at                :datetime         not null
#  account_id                :bigint           not null
#  import_batch_id           :bigint
#  opportunity_salesforce_id :string
#  salesforce_id             :string           not null
#
# Indexes
#
#  index_mazda_orders_on_account_id                          (account_id)
#  index_mazda_orders_on_account_id_and_delivery_video_sent  (account_id,delivery_video_sent)
#  index_mazda_orders_on_account_id_and_policy_registered    (account_id,policy_registered)
#  index_mazda_orders_on_account_id_and_registration_status  (account_id,registration_status)
#  index_mazda_orders_on_account_id_and_salesforce_id        (account_id,salesforce_id) UNIQUE
#  index_mazda_orders_on_advisor_name_normalized             (advisor_name_normalized)
#  index_mazda_orders_on_city                                (city)
#  index_mazda_orders_on_import_batch_id                     (import_batch_id)
#  index_mazda_orders_on_opportunity_salesforce_id           (opportunity_salesforce_id)
#  index_mazda_orders_on_order_date                          (order_date)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id) ON DELETE => cascade
#  fk_rails_...  (import_batch_id => mazda_import_batches.id) ON DELETE => nullify
#
class MazdaOrder < ApplicationRecord
  include MazdaAdvisorNameNormalizable

  WON_STATUSES = %w[Cerrado Facturado Entrega].freeze

  belongs_to :account
  belongs_to :import_batch, class_name: 'MazdaImportBatch', optional: true

  validates :salesforce_id, presence: true, uniqueness: { scope: :account_id }

  scope :won, -> { where(status: WON_STATUSES) }
  scope :in_range, ->(from, to) { where(order_date: from..to) }

  def days_order_to_delivery
    return nil if order_date.blank? || delivery_date.blank?

    (delivery_date - order_date).to_i
  end

  def won?
    WON_STATUSES.include?(status)
  end
end
