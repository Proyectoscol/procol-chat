# Diagnóstico remoto del programa de escritorio Mazda Sync: recibe el
# log.txt completo de una corrida que falló en el computador de la
# clienta, autenticado por api_access_token (mismo mecanismo que
# import_batches). Solo escritura (create) — no hay vista propia todavía,
# se revisan por consola (MazdaClientLog.order(created_at: :desc)).
class Api::V1::Accounts::Mazda::ClientLogsController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?

  def create
    content = params[:content].to_s
    return render json: { error: 'content is required' }, status: :unprocessable_entity if content.blank?

    log = Current.account.mazda_client_logs.create!(content: content, source: params[:source])
    render json: { id: log.id }
  end
end
