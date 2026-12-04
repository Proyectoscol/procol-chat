# Publica y sirve builds del programa de escritorio Mazda Sync, para que
# el propio .exe/.app pueda auto-actualizarse sin necesitar una cuenta de
# GitHub (el repo de ese programa es privado a propósito).
#
# IMPORTANTE — separación de credenciales: #create (subir un build nuevo)
# y #latest (consultar/descargar el más reciente) comparten el mismo
# mecanismo de auth (api_access_token + check_admin_authorization?), pero
# el token usado para #create por el workflow de CI debe ser de un
# usuario DISTINTO al que queda horneado dentro del propio .exe de la
# clienta (ver _baked_config.py / MAZDA_WEBHOOK_TOKEN). Si fuera el mismo
# token, cualquiera que extrajera el binario distribuido podría subir un
# build malicioso que luego se auto-instalaría solo en su máquina.
class Api::V1::Accounts::Mazda::AppBuildsController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?

  def create
    platform = params[:platform].to_s
    version = params[:version].to_s
    file = params[:file]

    return render json: { error: 'version is required' }, status: :unprocessable_entity if version.blank?
    return render json: { error: "platform must be one of #{MazdaAppBuild::PLATFORMS}" }, status: :unprocessable_entity unless MazdaAppBuild::PLATFORMS.include?(platform)
    return render json: { error: 'file is required' }, status: :unprocessable_entity if file.blank?

    build = Current.account.mazda_app_builds.create!(platform: platform, version: version, uploaded_by: Current.user)
    build.file.attach(file)
    render json: { id: build.id, version: build.version, platform: build.platform }
  end

  def latest
    build = Current.account.mazda_app_builds.latest_for(params[:platform].to_s)
    return render json: { version: nil } if build.nil? || !build.file.attached?

    render json: {
      version: build.version,
      download_url: rails_blob_url(build.file, host: request.base_url)
    }
  end
end
