# == Schema Information
#
# Table name: installation_configs
#
#  id               :bigint           not null, primary key
#  locked           :boolean          default(TRUE), not null
#  name             :string           not null
#  serialized_value :jsonb            not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#
# Indexes
#
#  index_installation_configs_on_name                 (name) UNIQUE
#  index_installation_configs_on_name_and_created_at  (name,created_at) UNIQUE
#
class InstallationConfig < ApplicationRecord
  CAPTAIN_LLM_CONFIG_KEYS = %w[
    CAPTAIN_OPEN_AI_API_KEY
    CAPTAIN_OPEN_AI_ENDPOINT
    CAPTAIN_OPEN_AI_MODEL
  ].freeze

  RESTART_REQUIRED_CONFIG_KEYS = (CAPTAIN_LLM_CONFIG_KEYS + %w[
    LANGFUSE_BASE_URL
    LANGFUSE_PUBLIC_KEY
    LANGFUSE_SECRET_KEY
    OTEL_PROVIDER
  ]).freeze

  # https://stackoverflow.com/questions/72970170/upgrading-to-rails-6-1-6-1-causes-psychdisallowedclass-tried-to-load-unspecif
  # https://discuss.rubyonrails.org/t/cve-2022-32224-possible-rce-escalation-bug-with-serialized-columns-in-active-record/81017
  # FIX ME : fixes breakage of installation config. we need to migrate.
  # Fix configuration in application.rb
  serialize :serialized_value, coder: YAML, type: ActiveSupport::HashWithIndifferentAccess, default: {}.with_indifferent_access

  # Logos de la marca subidos desde Super Admin -> Custom Branding. Cada
  # config de tipo "image" (LOGO, LOGO_DARK, LOGO_THUMBNAIL) guarda su
  # archivo aquí y deja en `value` la URL servible, que es lo que leen las
  # vistas, el widget y los correos. Sin esto habría que dejar el archivo en
  # public/, que se pierde en cada redeploy de la imagen Docker.
  # Sin SVG a propósito: un SVG puede llevar JavaScript, y Rails lo fuerza a
  # descarga (content_types_to_serve_as_binary) justo para no servirlo en
  # línea desde el mismo origen. Estos formatos sí se sirven inline sin
  # tocar la política global de ActiveStorage.
  BRAND_IMAGE_CONTENT_TYPES = %w[image/png image/jpeg image/webp].freeze

  has_one_attached :image
  validate :acceptable_brand_image, if: -> { image.attached? && image.changed? }

  before_validation :set_lock
  validates :name, presence: true

  def acceptable_brand_image
    return if BRAND_IMAGE_CONTENT_TYPES.include?(image.content_type)

    errors.add(:image, "debe ser PNG, JPEG o WebP (recibido: #{image.content_type})")
  end

  def image_url
    return nil unless image.attached?

    Rails.application.routes.url_helpers.rails_blob_path(image, only_path: true)
  end
  validate :saml_sso_users_check, if: -> { name == 'ENABLE_SAML_SSO_LOGIN' }

  # TODO: Get rid of default scope
  # https://stackoverflow.com/a/1834250/939299
  default_scope { order(created_at: :desc) }
  scope :editable, -> { where(locked: false) }

  after_commit :clear_cache

  def value
    serialized_value[:value]
  end

  def value=(value_to_assigned)
    self.serialized_value = {
      value: value_to_assigned
    }.with_indifferent_access
  end

  private

  def set_lock
    self.locked = true if locked.nil?
  end

  def clear_cache
    GlobalConfig.clear_cache
  end

  def saml_sso_users_check
    return unless value == false || value == 'false'
    return unless User.exists?(provider: 'saml')

    errors.add(:base, 'Cannot disable SAML SSO login while users are using SAML authentication')
  end
end
