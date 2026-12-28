# == Schema Information
#
# Table name: mazda_advisor_notes
#
#  id                      :bigint           not null, primary key
#  advisor_name            :string           not null
#  advisor_name_normalized :string           not null
#  body                    :text             not null
#  city                    :string
#  filters                 :jsonb            not null
#  outcome                 :string
#  review_on               :date             not null
#  reviewed_at             :datetime
#  snapshot                :jsonb            not null
#  status                  :string           default("pending"), not null
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  account_id              :bigint           not null
#  author_id               :bigint           not null
#  parent_note_id          :bigint
#
# Indexes
#
#  idx_mazda_notes_on_account_and_advisor       (account_id,advisor_name_normalized)
#  idx_mazda_notes_on_account_status_review     (account_id,status,review_on)
#  index_mazda_advisor_notes_on_account_id      (account_id)
#  index_mazda_advisor_notes_on_parent_note_id  (parent_note_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id) ON DELETE => cascade
#
class MazdaAdvisorNote < ApplicationRecord
  STATUSES = %w[pending reviewed].freeze
  # Resultado al cerrar. `no_data` cubre el caso real de revisar un periodo
  # en el que el asesor no tuvo actividad: no es que empeorara, es que no
  # hay con qué compararlo.
  OUTCOMES = %w[improved worsened no_data].freeze

  belongs_to :account
  belongs_to :author, class_name: 'User'
  belongs_to :parent_note, class_name: 'MazdaAdvisorNote', optional: true
  has_many :follow_ups, class_name: 'MazdaAdvisorNote', foreign_key: :parent_note_id,
                        inverse_of: :parent_note, dependent: :nullify

  validates :advisor_name_normalized, :advisor_name, :body, :review_on, presence: true
  validates :status, inclusion: { in: STATUSES }
  validates :outcome, inclusion: { in: OUTCOMES }, allow_nil: true
  validate :outcome_only_when_reviewed

  scope :pending, -> { where(status: 'pending') }
  scope :for_advisor, ->(key) { where(advisor_name_normalized: key) }
  scope :due_on_or_before, ->(date) { pending.where(review_on: ..date) }

  # Notas que un account_user puede ver: las de los asesores cuyos datos ya
  # alcanza. Hereda report_filter_scope en vez de inventar un modelo de
  # permisos propio, así que el gerente de Manizales ve las de Manizales sin
  # que haya que mantener dos reglas en paralelo.
  scope :visible_to, lambda { |account_user|
    cities = Array(account_user.report_filter_scope&.dig('city')).reject(&:blank?)
    next all if cities.blank?

    where(city: cities)
  }

  def reviewed?
    status == 'reviewed'
  end

  private

  def outcome_only_when_reviewed
    return if outcome.blank? || reviewed?

    errors.add(:outcome, 'solo se puede fijar al marcar la nota como revisada')
  end
end
