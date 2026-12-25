module Enterprise::Api::V1::Accounts::AgentsController
  def create
    super
    return if @agent.blank?

    associate_agent_with_custom_role
  end

  def update
    super
    associate_agent_with_custom_role
  end

  private

  def agents
    super.includes(:sip_identities)
  end

  def associate_agent_with_custom_role
    # El frontend manda custom_role_id ANIDADO bajo :agent, no en la raíz.
    # Leyendo params[:custom_role_id] siempre salía nil, así que cada
    # guardado de un agente borraba su rol custom. Solo se nota con la
    # feature custom_roles activada; con ella apagada el rol no se podía
    # asignar de todos modos.
    custom_role_id = agent_params[:custom_role_id]

    # Los roles custom son una feature de pago: se bloquea asignar uno si
    # está apagada, pero se permite limpiar un custom_role_id viejo que
    # quedara de antes de una bajada de plan.
    return if custom_role_id.present? && !Current.account.feature_enabled?('custom_roles')

    @agent.current_account_user.update!(custom_role_id: custom_role_id)
  end
end
