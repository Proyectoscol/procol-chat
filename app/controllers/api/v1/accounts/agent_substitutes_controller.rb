class Api::V1::Accounts::AgentSubstitutesController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?
  before_action :fetch_substitute, only: [:update, :destroy]

  def index
    @agent_substitutes = Current.account.agent_substitutes.order(:user_id)
  end

  def create
    @agent_substitute = Current.account.agent_substitutes.new(
      substitute_params.merge(created_by_id: current_user.id)
    )
    @agent_substitute.save!
  end

  def update
    @agent_substitute.update!(substitute_params)
  end

  def destroy
    @agent_substitute.destroy!
    head :ok
  end

  private

  def fetch_substitute
    @agent_substitute = Current.account.agent_substitutes.find(params[:id])
  end

  def substitute_params
    params.permit(:user_id, :substitute_user_id)
  end
end
