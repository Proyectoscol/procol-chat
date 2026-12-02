class Api::V1::Accounts::Mazda::DataQualityFlagsController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?
  before_action :fetch_flag, only: [:update]

  def index
    @flags = Current.account.mazda_data_quality_flags.order(detected_at: :desc)
    @flags = @flags.where(status: params[:status]) if params[:status].present?
  end

  def update
    @flag.update!(
      status: flag_params[:status],
      resolution_note: flag_params[:resolution_note],
      reviewed_by_id: current_user.id,
      reviewed_at: Time.current
    )
  end

  private

  def fetch_flag
    @flag = Current.account.mazda_data_quality_flags.find(params[:id])
  end

  def flag_params
    params.permit(:status, :resolution_note)
  end
end
