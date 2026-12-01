# Notas generales de la lista de espera -- pedido explicito del usuario
# (2026-11-30), ver Calendario::WaitlistNote. Sin #update a proposito: una
# nota que cambia se borra y se crea de nuevo, no se edita in-place.
class Api::V1::Accounts::Calendario::WaitlistNotesController < Api::V1::Accounts::BaseController
  wrap_parameters :waitlist_note, include: %i[body]

  before_action :check_authorization
  before_action :fetch_note, only: [:destroy]

  def index
    render json: Current.account.calendario_waitlist_notes.ordered.map { |note| serialize(note) }
  end

  def create
    note = Current.account.calendario_waitlist_notes.create!(note_params)
    render json: serialize(note)
  rescue ActiveRecord::RecordInvalid => e
    render json: { error: e.record.errors.full_messages.join(', ') }, status: :unprocessable_entity
  end

  def destroy
    @note.destroy!
    head :no_content
  end

  private

  def fetch_note
    @note = Current.account.calendario_waitlist_notes.find(params[:id])
  end

  def note_params
    params.require(:waitlist_note).permit(:body)
  end

  def serialize(note)
    { id: note.id, body: note.body, created_at: note.created_at }
  end

  def check_authorization
    authorize(:'calendario/waitlist_notes')
  end
end
