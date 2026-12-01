class Api::V1::Accounts::Calendario::WaitlistEntriesController < Api::V1::Accounts::BaseController
  wrap_parameters :waitlist_entry, include: %i[contact_id professional_id specialty_id service_id notes status]

  before_action :check_authorization
  before_action :fetch_entry, only: [:update, :destroy]

  # Pedido explicito del usuario (2026-11-30): una pestana de profesional
  # debe ver tanto sus entradas puntuales COMO las de especialidad que le
  # aplican (paciente al que "le da igual el doctor", scope.id que incluya
  # cualquier profesional de esa especialidad) -- de ahi el .or() en vez de
  # un simple where(professional_id:).
  def index
    entries = Current.account.calendario_waitlist_entries
                     .includes(:professional, :specialty, :service, contact: :payer).pending
    entries = scoped_to_professional(entries) if params[:professional_id].present?
    render json: entries.order(created_at: :asc).map { |entry| serialize(entry) }
  end

  # Para la alerta de "ya estuvo en lista de espera para este profesional y
  # servicio" en el formulario de agregar -- deliberadamente no reusa #index
  # (que solo trae pending, para la lista normal): aqui si importa el
  # historico completo (fulfilled/cancelled tambien cuentan como "ya estuvo
  # antes"), pero solo se necesita saber si existe, no traer los datos. Solo
  # aplica al camino de profesional puntual -- una entrada de especialidad no
  # tiene un "duplicado" tan claro (varios pacientes nuevos esperando la
  # misma especialidad es normal, no un error de captura).
  def check_duplicate
    exists = params[:professional_id].present? && Current.account.calendario_waitlist_entries.exists?(
      contact_id: params[:contact_id], professional_id: params[:professional_id], service_id: params[:service_id]
    )
    render json: { exists: exists }
  end

  def create
    entry = Current.account.calendario_waitlist_entries.create!(entry_params)
    render json: serialize(entry)
  rescue ActiveRecord::RecordInvalid => e
    render json: { error: e.record.errors.full_messages.join(', ') }, status: :unprocessable_entity
  end

  def update
    @entry.update!(entry_params)
    render json: serialize(@entry)
  rescue ActiveRecord::RecordInvalid => e
    render json: { error: e.record.errors.full_messages.join(', ') }, status: :unprocessable_entity
  end

  def destroy
    @entry.destroy!
    head :no_content
  end

  private

  def fetch_entry
    @entry = Current.account.calendario_waitlist_entries.find(params[:id])
  end

  def scoped_to_professional(entries)
    professional = Current.account.calendario_professionals.find_by(id: params[:professional_id])
    return entries.for_professional(params[:professional_id]) if professional&.specialty_id.blank?

    entries.where(professional_id: params[:professional_id])
           .or(entries.where(specialty_id: professional.specialty_id))
  end

  def entry_params
    params.require(:waitlist_entry).permit(:contact_id, :professional_id, :specialty_id, :service_id, :notes, :status)
  end

  def serialize(entry)
    {
      id: entry.id, status: entry.status, notes: entry.notes, origin: entry.origin, created_at: entry.created_at,
      contact_id: entry.contact_id, contact_name: entry.contact.name, contact_phone_number: entry.contact.phone_number,
      contact_payer_name: entry.contact.payer&.name, contact_payer_kind: entry.contact.payer&.kind,
      professional_id: entry.professional_id, professional_name: entry.professional&.name,
      specialty_id: entry.specialty_id, specialty_name: entry.specialty&.name,
      service_id: entry.service_id, service_name: entry.service.name
    }
  end

  def check_authorization
    authorize(:'calendario/waitlist_entries')
  end
end
