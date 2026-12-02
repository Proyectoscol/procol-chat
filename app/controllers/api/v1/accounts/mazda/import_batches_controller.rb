class Api::V1::Accounts::Mazda::ImportBatchesController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?

  def index
    @import_batches = Current.account.mazda_import_batches.order(created_at: :desc).limit(50)
  end

  def show
    @import_batch = Current.account.mazda_import_batches.find(params[:id])
  end

  def create
    file = params[:file]
    return render json: { error: 'file is required' }, status: :unprocessable_entity if file.blank?

    batch = Current.account.mazda_import_batches.new(
      file_type: params[:file_type],
      original_filename: file.original_filename,
      uploaded_at: Time.current,
      uploaded_by_id: current_user.id
    )
    batch.source_file.attach(file)
    batch.save!

    render json: { id: batch.id, status: batch.status }
  end
end
