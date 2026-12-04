# == Schema Information
#
# Table name: mazda_app_builds
#
#  id             :bigint           not null, primary key
#  platform       :string           not null
#  version        :string           not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  account_id     :bigint           not null
#  uploaded_by_id :bigint
#
# Indexes
#
#  idx_on_account_id_platform_created_at_0b190b57e2  (account_id,platform,created_at)
#  index_mazda_app_builds_on_account_id              (account_id)
#  index_mazda_app_builds_on_uploaded_by_id          (uploaded_by_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id) ON DELETE => cascade
#  fk_rails_...  (uploaded_by_id => users.id) ON DELETE => nullify
#
# Un build publicado del programa de escritorio Mazda Sync (colautos-
# mazda-sync), subido por el workflow de GitHub Actions tras compilar.
# El .exe/.app de la clienta consulta #latest_for con su mismo
# api_access_token para auto-actualizarse sin necesitar cuenta de GitHub
# (ese repo es privado a propósito — tiene credenciales horneadas).
class MazdaAppBuild < ApplicationRecord
  PLATFORMS = %w[windows mac].freeze

  belongs_to :account
  belongs_to :uploaded_by, class_name: 'User', optional: true
  has_one_attached :file

  validates :platform, inclusion: { in: PLATFORMS }
  validates :version, presence: true

  scope :latest_for, ->(platform) { where(platform: platform).order(created_at: :desc).first }
end
