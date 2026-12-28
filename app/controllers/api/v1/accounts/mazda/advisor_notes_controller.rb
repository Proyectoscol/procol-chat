class Api::V1::Accounts::Mazda::AdvisorNotesController < Api::V1::Accounts::BaseController
  before_action :set_note, only: [:show]

  def index
    @notes = policy_scope(MazdaAdvisorNote.where(account: Current.account))
             .order(status: :asc, review_on: :asc)
    @notes = @notes.for_advisor(params[:advisor]) if params[:advisor].present?
    render json: @notes.map { |note| serialize(note) }
  end

  def show
    render json: serialize(@note)
  end

  def create
    authorize(Current.account, :create?, policy_class: Mazda::AdvisorNotePolicy)

    note = MazdaAdvisorNote.new(note_attributes)
    return render json: { error: note.errors.full_messages.join(', ') }, status: :unprocessable_entity unless note.save

    render json: serialize(note), status: :created
  end

  private

  def set_note
    @note = policy_scope(MazdaAdvisorNote.where(account: Current.account)).find(params[:id])
    authorize(@note, :show?, policy_class: Mazda::AdvisorNotePolicy)
  end

  def policy_scope(scope)
    Mazda::AdvisorNotePolicy::Scope.new(pundit_user, scope).resolve
  end

  # El snapshot lo calcula el servidor a partir de los filtros, no lo manda
  # el cliente: si viniera del navegador, cualquiera podría congelar cifras
  # que nunca existieron y la comparación posterior no probaría nada.
  def note_attributes
    advisor_key = params.require(:advisor)
    builder = Mazda::ReportBuilder.new(Current.account, snapshot_filters)

    frozen_context(advisor_key, builder).merge(
      account: Current.account,
      author: Current.user,
      body: params.require(:body),
      review_on: params.require(:review_on),
      parent_note_id: params[:parent_note_id]
    )
  end

  def frozen_context(advisor_key, builder)
    {
      advisor_name_normalized: advisor_key,
      advisor_name: builder.display_name_for(advisor_key),
      city: Array(params[:filters]&.dig(:city)).reject(&:blank?).first,
      filters: snapshot_filters.merge(preset: params[:preset]).compact,
      snapshot: builder.dashboard_cards.to_h { |card| [card[:key], card[:value]] }
    }
  end

  def snapshot_filters
    params.fetch(:filters, {}).permit(:since, :until, city: [], advisor: []).to_h.symbolize_keys
  end

  def serialize(note)
    note.as_json(only: %w[id advisor_name advisor_name_normalized city body filters snapshot
                          review_on status outcome reviewed_at created_at])
        .merge('author_name' => note.author.name)
  end
end
