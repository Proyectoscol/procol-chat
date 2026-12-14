# == Schema Information
#
# Table name: agent_substitutes
#
#  id                 :bigint           not null, primary key
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  account_id         :bigint           not null
#  created_by_id      :bigint
#  substitute_user_id :bigint           not null
#  user_id            :bigint           not null
#
# Indexes
#
#  index_agent_substitutes_on_account_id              (account_id)
#  index_agent_substitutes_on_account_id_and_user_id  (account_id,user_id) UNIQUE
#  index_agent_substitutes_on_created_by_id           (created_by_id)
#  index_agent_substitutes_on_substitute_user_id      (substitute_user_id)
#  index_agent_substitutes_on_user_id                 (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id) ON DELETE => cascade
#  fk_rails_...  (created_by_id => users.id) ON DELETE => nullify
#  fk_rails_...  (substitute_user_id => users.id) ON DELETE => cascade
#  fk_rails_...  (user_id => users.id) ON DELETE => cascade
#

class AgentSubstitute < ApplicationRecord
  belongs_to :account
  belongs_to :user
  belongs_to :substitute_user, class_name: 'User'
  belongs_to :created_by, class_name: 'User', optional: true

  validates :user_id, uniqueness: { scope: :account_id }
  validate :substitute_must_differ_from_agent

  private

  def substitute_must_differ_from_agent
    return if user_id.blank? || substitute_user_id.blank? || user_id != substitute_user_id

    errors.add(:substitute_user_id, 'must be different from the agent')
  end
end
