# == Schema Information
#
# Table name: mazda_invoices
#
#  id                      :bigint           not null, primary key
#  advisor_name            :string
#  advisor_name_normalized :string
#  agreement_name          :string
#  asset_name              :string
#  billed_to_document      :string
#  billed_to_document_type :string
#  billed_to_name          :string
#  branch                  :string
#  color                   :string
#  dealer                  :string
#  engine                  :string
#  invoice_reference       :string
#  line                    :string
#  manufacture_vis         :string
#  model_year              :integer
#  offer_reference         :string
#  option                  :string
#  order_identifier        :string
#  public_sale_count       :integer          not null
#  purchase_date           :datetime
#  purchase_date_mcol      :date
#  raw_payload             :jsonb            not null
#  replaces_invoice_name   :string
#  subtotal                :decimal(14, 2)
#  total_invoiced          :decimal(14, 2)
#  turn_over               :decimal(14, 2)
#  version_code            :string
#  vin                     :string
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  account_id              :bigint           not null
#  import_batch_id         :bigint
#  salesforce_id           :string           not null
#
# Indexes
#
#  index_mazda_invoices_on_account_id                    (account_id)
#  index_mazda_invoices_on_account_id_and_salesforce_id  (account_id,salesforce_id) UNIQUE
#  index_mazda_invoices_on_advisor_name_normalized       (advisor_name_normalized)
#  index_mazda_invoices_on_import_batch_id               (import_batch_id)
#  index_mazda_invoices_on_order_identifier              (order_identifier)
#  index_mazda_invoices_on_purchase_date                 (purchase_date)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id) ON DELETE => cascade
#  fk_rails_...  (import_batch_id => mazda_import_batches.id) ON DELETE => nullify
#
# "public_sale_count" (Salesforce: "Venta público") no es un conteo booleano:
# viene en 1 (factura válida) o -1 (nota crédito/reversión de otra factura).
# Hay que SUMARLO para obtener el neto por línea/periodo, nunca contar filas
# — contar filas da un número mayor al real porque incluye reversiones.
class MazdaInvoice < ApplicationRecord
  include MazdaAdvisorNameNormalizable

  belongs_to :account
  belongs_to :import_batch, class_name: 'MazdaImportBatch', optional: true

  validates :salesforce_id, presence: true, uniqueness: { scope: :account_id }
end
