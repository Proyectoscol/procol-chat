# Ajustar esta lista cuando se confirme el flujo completo de estados de pedido en Salesforce.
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
