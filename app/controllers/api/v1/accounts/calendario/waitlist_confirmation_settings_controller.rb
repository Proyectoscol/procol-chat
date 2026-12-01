# Recurso singular (resource, no resources): un solo registro por cuenta
# -- ver Calendario::WaitlistConfirmationSetting. show siempre devuelve algo
# (find_or_initialize, nunca 404) para que el formulario de Ajustes pueda
# precargarse igual la primera vez, antes de que exista una fila real.
class Api::V1::Accounts::Calendario::WaitlistConfirmationSettingsController < Api::V1::Accounts::BaseController
  wrap_parameters :waitlist_confirmation_setting, include: %i[inbox_id content_sid friendly_name variable_mapping active test_mode]

  before_action :check_authorization

  def show
    render json: serialize(setting)
  end

  def update
    setting.assign_attributes(setting_params)
    setting.save!
    render json: serialize(setting)
  rescue ActiveRecord::RecordInvalid => e
    render json: { error: e.record.errors.full_messages.join(', ') }, status: :unprocessable_entity
  end

  private

  def setting
    @setting ||= Current.account.calendario_waitlist_confirmation_setting ||
                 Current.account.build_calendario_waitlist_confirmation_setting
  end

  def setting_params
    params.require(:waitlist_confirmation_setting).permit(:inbox_id, :content_sid, :friendly_name, :active, :test_mode,
                                                          variable_mapping: {})
  end

  def serialize(setting)
    {
      id: setting.id, inbox_id: setting.inbox_id, inbox_name: setting.inbox&.name,
      content_sid: setting.content_sid, friendly_name: setting.friendly_name,
      variable_mapping: setting.variable_mapping, active: setting.active, test_mode: setting.test_mode
    }
  end

  def check_authorization
    authorize(:'calendario/waitlist_confirmation_settings')
  end
end
