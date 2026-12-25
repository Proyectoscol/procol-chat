class Api::V1::Accounts::Mazda::ReportsController < Api::V1::Accounts::BaseController
  # Pundit en vez de check_admin_authorization?: ese exige administrator?, que
  # ningún rol custom cumple (ver Mazda::ReportPolicy).
  before_action :authorize_report

  def show
    builder = Mazda::ReportBuilder.new(Current.account, report_params)

    render json: {
      filter_options: builder.filter_options,
      summary: builder.summary,
      anomalies: anomalies_json(builder.anomalies),
      orders_by_month: builder.orders_by_month,
      orders_by_city: builder.orders_breakdown(:city),
      orders_by_line: builder.orders_breakdown(:line),
      orders_by_line_and_version: builder.orders_breakdown_by_line_and_version,
      orders_by_color: builder.orders_breakdown(:color),
      orders_by_bank: builder.orders_breakdown(:bank),
      orders_by_campaign_origin: builder.orders_breakdown(:campaign_origin),
      orders_by_soat_insurer: builder.orders_breakdown(:soat_insurer),
      orders_by_policy_insurer: builder.orders_breakdown(:policy_insurer),
      orders_by_delivery_duration: builder.orders_breakdown(:delivery_duration),
      orders_by_status: builder.orders_by_status,
      credit_and_trade_in: builder.credit_and_trade_in_stats,
      advisor_ranking: builder.advisor_ranking,
      advisor_line_breakdown: builder.advisor_line_breakdown,
      invoiced_advisor_line_breakdown: builder.invoiced_advisor_line_breakdown,
      delivered_advisor_line_breakdown: builder.advisor_line_breakdown(scope: :delivered),
      invoiced_orders_by_line: builder.invoiced_orders_by_line,
      delivered_orders_by_line: builder.delivered_orders_by_line,
      advisor_funnel: builder.advisor_funnel,
      # Mismo builder que el comparador: la tabla se recorta por la selección
      # de arriba, no por el filtro de Asesor, que dejaría solo a uno.
      advisor_comparison: scoreboard_builder.advisor_comparison,
      completeness_by_city: builder.opportunities_completeness_by(:city),
      completeness_by_opportunity_type: builder.opportunities_completeness_by(:opportunity_type),
      completeness_by_product_line: builder.opportunities_completeness_by(:product_line),
      opportunities_by_line: builder.opportunities_breakdown(:product_line),
      opportunities_by_month_and_type: builder.opportunities_by_month_and_type,
      opportunities_by_stage: builder.opportunities_breakdown(:stage),
      opportunities_by_temperature: builder.opportunities_breakdown(:temperature),
      opportunities_by_quoting_other_brand: builder.opportunities_breakdown(:quoting_other_brand),
      opportunities_by_vehicle_use: builder.opportunities_breakdown(:vehicle_use),
      opportunities_by_who_uses_vehicle: builder.opportunities_breakdown(:who_uses_vehicle),
      opportunities_by_marital_status: builder.opportunities_breakdown(:marital_status),
      opportunities_by_occupation: builder.opportunities_breakdown(:occupation),
      opportunities_by_monthly_income: builder.opportunities_by_monthly_income_range,
      stage_cross_opportunity_type: builder.stage_cross(:opportunity_type),
      stage_cross_origin: builder.stage_cross(:source),
      closing_rate_by_city: builder.closing_rate_by_city,
      msi_nps_ranking: builder.msi_nps_ranking,
      backlog_matrix: builder.backlog_matrix,
      pedidos_pendientes_ranking: builder.pedidos_pendientes_ranking,
      acumulado_oportunidades_3_meses: builder.acumulado_oportunidades_3_meses,
      acumulado_facturacion_3_meses: builder.acumulado_facturacion_3_meses,
      evolucion_asesor_mes: builder.evolucion_asesor_mes,
      dashboard_cards: builder.dashboard_cards,
      dashboard_breadcrumb: builder.dashboard_breadcrumb,
      breakdown_level: builder.breakdown_level,
      # Para que la UI muestre estos filtros como fijos en vez de ofrecer
      # quitarlos; el servidor ya los fuerza pase lo que pase.
      filter_scope: Current.account_user.report_filter_scope.presence || {},
      advisor_scoreboard: scoreboard_builder.advisor_scoreboard,
      live_run_at: builder.live_run_at
    }
  end

  def drilldown
    builder = Mazda::ReportBuilder.new(Current.account, report_params)
    render json: builder.drilldown(
      source: params[:source], dimensions: drilldown_dimensions, scope: params[:scope] || 'all'
    )
  rescue ArgumentError => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  private

  # El "record" es la cuenta porque el informe no es un modelo: la política se
  # pasa explícita en vez de inventar una clase vacía solo para que Pundit la
  # infiera.
  # El comparador ignora el filtro de Asesor a propósito: estando dentro de
  # un asesor, respetarlo lo dejaría solo a él y sin nadie con quien
  # compararse. El de Ciudad sí se respeta (en Pereira solo salen los de
  # Pereira). Un asesor fijado por report_filter_scope no se puede soltar:
  # ahí la restricción manda sobre la comodidad.
  def scoreboard_builder
    locked = Current.account_user.report_filter_scope.presence || {}
    params = report_params
    params = params.except(:advisor) unless locked.key?('advisor')
    Mazda::ReportBuilder.new(Current.account, params)
  end

  def authorize_report
    authorize(Current.account, "#{action_name}?".to_sym, policy_class: Mazda::ReportPolicy)
  end

  def drilldown_dimensions
    params.permit(dimensions: {}).to_h[:dimensions] || {}
  end

  def anomalies_json(flags)
    flags.map do |flag|
      {
        id: flag.id, flag_type: flag.flag_type, severity: flag.severity, subject: flag.subject,
        description: flag.description, status: flag.status, resolution_note: flag.resolution_note,
        source_table: flag.source_table, source_id: flag.source_id, detected_at: flag.detected_at
      }
    end
  end

  def report_params
    permitted = params.permit(
      :since, :until, :compare,
      city: [], advisor: [], line: [], product: [], opportunity_type: [], origin: [], stage: [], temperature: [], status: []
    ).to_h.symbolize_keys

    apply_filter_scope(permitted)
  end

  # Punto único donde se fuerza el scope del agente, antes de que los filtros
  # lleguen al builder. Va aquí y no dentro de Mazda::ReportBuilder porque el
  # builder tiene DOS caminos de filtrado (apply_filters para las tablas,
  # city_matches?/advisor_matches? para los snapshots en vivo): forzar en uno
  # dejaría el otro abierto. Aquí lo comparten show y drilldown, que es el
  # que devuelve registros individuales con datos personales.
  def apply_filter_scope(permitted)
    scope = Current.account_user.report_filter_scope.presence || {}

    scope.each do |key, allowed|
      allowed = Array(allowed).reject(&:blank?)
      next if allowed.blank?

      permitted[key.to_sym] = narrow_to_scope(permitted[key.to_sym], allowed)
    end
    permitted
  end

  # Nunca devuelve vacío cuando hay scope: un arreglo vacío significa "sin
  # filtro" para el builder (ver apply_filters), así que pedir una ciudad
  # ajena daría acceso a TODAS en vez de a ninguna. Si lo pedido no cruza con
  # lo permitido, se cae al scope completo.
  def narrow_to_scope(requested, allowed)
    values = Array(requested).reject(&:blank?)
    return allowed if values.blank?

    (values & allowed).presence || allowed
  end
end
