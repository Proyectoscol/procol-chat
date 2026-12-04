# Queries derivadas para el reporte Mazda (ver SPEC.md, sección "Tablas/vistas
# derivadas para el dashboard"). No son tablas nuevas: todo se calcula sobre
# mazda_orders / mazda_opportunities ya cargadas.
class Mazda::ReportBuilder
  # advisor filtra por advisor_name_normalized (no advisor_name): pedidos y
  # oportunidades vienen de dos exports de Salesforce distintos y el mismo
  # asesor puede tener mayúsculas/tildes/espacios distintos en cada uno
  # (ver SPEC.md, "Auditoría del cruce pedidos ↔ asesor").
  ORDER_FILTER_COLUMNS = {
    city: :city, advisor: :advisor_name_normalized, line: :line, product: :product_name, status: :status
  }.freeze
  OPPORTUNITY_FILTER_COLUMNS = {
    city: :city, advisor: :advisor_name_normalized, opportunity_type: :opportunity_type,
    origin: :source, stage: :stage, temperature: :temperature
  }.freeze

  # Orden real del flujo de un pedido (confirmado contra pedidos.xlsx), no
  # alfabético ni por conteo — así se lee la comparativa de asesores de
  # izquierda a derecha como el proceso real. "Anulado" no es parte del
  # flujo (es un estado terminal de cancelación que puede ocurrir en
  # cualquier punto), por eso va aparte al final en vez de intercalado.
  STATUS_ORDER = %w[Radicado Enviado Facturado Matrícula Alistamiento Entrega Cerrado Anulado].freeze

  # Orden fijo de abajo hacia arriba para la gráfica apilada de asesor ×
  # línea — pedido explícito del usuario para que siempre se lea igual sin
  # importar el volumen de cada modelo. Si un modelo no está en esta lista
  # (uno nuevo que Salesforce agregue), se añade al final por frecuencia en
  # vez de desaparecer.
  LINE_ORDER = [
    'Mazda 2 Hatchback', 'Mazda 2 Sedán', 'Mazda 3', 'Mazda CX-30', 'Mazda CX-5',
    'Mazda CX-50', 'Mazda CX-60', 'Mazda CX-90', 'Mazda MX-5'
  ].freeze

  DRILLDOWN_COLUMNS = {
    'orders' => %w[
      salesforce_id opportunity_salesforce_id dealer branch city advisor_name order_number account_name order_date
      status line version_code product_name option model_year color list_price unit_price discount_pct total_price
      credit_approved bank trade_in delivery_date closing_date commercial_actions campaign_origin soat_insurer
      policy_insurer delivery_duration advisor_name_normalized
    ].freeze,
    'opportunities' => %w[
      salesforce_id account_name opportunity_name product_line opportunity_type stage source close_date
      account_created_at account_completeness_pct opportunity_completeness_pct temperature dealer_code branch city
      created_at_sf advisor_name quoting_other_brand vehicle_use who_uses_vehicle marital_status occupation
      monthly_income advisor_name_normalized
    ].freeze,
    'invoices' => %w[
      salesforce_id invoice_reference dealer branch billed_to_name asset_name vin version_code option model_year
      color purchase_date_mcol offer_reference subtotal total_invoiced replaces_invoice_name public_sale_count
      order_identifier advisor_name advisor_name_normalized agreement_name line purchase_date
    ].freeze
  }.freeze

  def initialize(account, params)
    @account = account
    @params = params
  end

  def summary
    orders = filtered_orders
    opportunities = filtered_opportunities
    compare_range = comparison_range
    compare_orders = compare_range ? filtered_orders(compare_range) : nil
    compare_opportunities = compare_range ? filtered_opportunities(compare_range) : nil

    {
      orders_count: orders.count,
      orders_count_previous: compare_orders&.count,
      opportunities_count: opportunities.count,
      opportunities_count_previous: compare_opportunities&.count,
      avg_opportunity_completeness: avg(opportunities, :opportunity_completeness_pct),
      avg_opportunity_completeness_previous: compare_opportunities ? avg(compare_opportunities, :opportunity_completeness_pct) : nil,
      avg_account_completeness: avg(opportunities, :account_completeness_pct),
      avg_account_completeness_previous: compare_opportunities ? avg(compare_opportunities, :account_completeness_pct) : nil
    }
  end

  # No aplica el rango de fechas seleccionado: da contexto del histórico completo.
  def orders_by_month
    account.mazda_orders.where.not(order_date: nil)
           .group("to_char(order_date, 'YYYY-MM')").count
           .sort.map { |month, count| { month: month, count: count } }
  end

  def orders_breakdown(column)
    group_count(filtered_orders, column)
  end

  def orders_breakdown_by_line_and_version
    counts = filtered_orders.where.not(line: nil).group(:line, :product_name).count
    total = counts.values.sum.to_f
    counts.map { |(line, product), count| { line: line, product_name: product, count: count, pct: pct(count, total) } }
          .sort_by { |row| -row[:count] }
  end

  def credit_and_trade_in_stats
    orders = filtered_orders
    {
      credit_approved_pct: ratio_pct(orders, :credit_approved),
      trade_in_pct: ratio_pct(orders, :trade_in)
    }
  end

  # El total se calcula sobre TODOS los pedidos filtrados (no solo los que
  # tienen asesor) para que la suma de esta tabla siempre reconcilie con
  # el KPI global de pedidos — un pedido sin asesor aparece como fila
  # "(Sin asesor)" en vez de desaparecer silenciosamente de la suma.
  def advisor_ranking
    orders = filtered_orders
    total = orders.count.to_f
    with_advisor = orders.where.not(advisor_name_normalized: nil)
    counts = with_advisor.group(:advisor_name_normalized, :city).count
    by_advisor = counts.group_by { |(advisor, _city), _count| advisor }

    rows = by_advisor.map do |advisor_key, advisor_rows|
      _, city = advisor_rows.max_by { |(_advisor, _city), count| count }&.first
      order_count = advisor_rows.sum { |_key, count| count }
      top_version = with_advisor.where(advisor_name_normalized: advisor_key).group(:line, :product_name).count.max_by { |_key, count| count }

      {
        advisor: display_name_for(advisor_key),
        advisor_key: advisor_key,
        city: city,
        orders_count: order_count,
        pct: pct(order_count, total),
        top_line: top_version&.first&.first,
        top_product_name: top_version&.first&.last
      }
    end

    without_advisor_count = orders.where(advisor_name_normalized: nil).count
    if without_advisor_count.positive?
      rows << {
        advisor: '(Sin asesor)', advisor_key: nil, city: nil, orders_count: without_advisor_count,
        pct: pct(without_advisor_count, total), top_line: nil, top_product_name: nil
      }
    end

    rows.sort_by { |row| -row[:orders_count] }
  end

  # Para la gráfica de barras apiladas asesor × línea (como el reporte de
  # Salesforce "Pedidos x asesor y línea" / "Vehículos entregados x
  # asesor"): un asesor por categoría, una serie por línea. `scope` decide
  # qué subconjunto de pedidos se cuenta: :all (todos los filtrados),
  # :delivered (con fecha de entrega registrada). "Facturación al público"
  # NO usa este método — ver invoiced_advisor_line_breakdown, que lee de
  # mazda_invoices en vez de un proxy sobre mazda_orders.
  def advisor_line_breakdown(scope: :all)
    orders = scoped_orders(scope).where.not(advisor_name_normalized: nil)
    counts = orders.group(:advisor_name_normalized, :line).count
    totals_by_advisor = counts.group_by { |(advisor, _line), _c| advisor }
                              .transform_values { |rows| rows.sum { |_k, c| c } }
    advisor_keys = totals_by_advisor.sort_by { |_key, total| -total }.map(&:first)
    lines = ordered_lines(orders)

    {
      advisors: advisor_keys.map { |key| { key: key, name: display_name_for(key) } },
      lines: lines,
      matrix: advisor_keys.map { |advisor_key| lines.map { |line| counts[[advisor_key, line]] || 0 } }
    }
  end

  # "Facturación al público" real: SUMA de public_sale_count por línea
  # sobre mazda_invoices (no mazda_orders) — ver filtered_invoices/
  # group_sum. Verificado contra Salesforce: 145 neto, exacto.
  def invoiced_orders_by_line
    group_sum(filtered_invoices, :line, :public_sale_count)
  end

  # Igual que advisor_line_breakdown, pero sobre mazda_invoices y sumando
  # public_sale_count en vez de contar filas (ver filtered_invoices).
  def invoiced_advisor_line_breakdown
    invoices = filtered_invoices.where.not(advisor_name_normalized: nil)
    sums = invoices.group(:advisor_name_normalized, :line).sum(:public_sale_count)
    totals_by_advisor = sums.group_by { |(advisor, _line), _sum| advisor }
                             .transform_values { |rows| rows.sum { |_k, sum| sum } }
    advisor_keys = totals_by_advisor.sort_by { |_key, total| -total }.map(&:first)
    lines = ordered_lines(invoices)

    {
      advisors: advisor_keys.map { |key| { key: key, name: display_name_for(key) } },
      lines: lines,
      matrix: advisor_keys.map { |advisor_key| lines.map { |line| sums[[advisor_key, line]] || 0 } }
    }
  end

  def delivered_orders_by_line
    group_count(scoped_orders(:delivered), :line)
  end

  # "Oportunidades creadas x mes y tipo" + acumulado: igual que el panel de
  # Salesforce, respeta el rango de fechas y demás filtros ya aplicados.
  def opportunities_by_month_and_type
    opportunities = filtered_opportunities.where.not(created_at_sf: nil, opportunity_type: nil)
    counts = opportunities.group("to_char(created_at_sf, 'YYYY-MM')", :opportunity_type).count
    months = counts.keys.map(&:first).uniq.sort
    types = counts.keys.map(&:last).uniq.sort

    running_total = 0
    cumulative = months.map do |month|
      running_total += types.sum { |type| counts[[month, type]] || 0 }
      running_total
    end

    {
      months: months,
      types: types,
      matrix: months.map { |month| types.map { |type| counts[[month, type]] || 0 } },
      cumulative: cumulative
    }
  end

  def opportunities_completeness_by(column)
    opportunities = filtered_opportunities.where.not(column => nil)
    opportunities.group(column).pluck(
      column,
      Arel.sql('round(avg(opportunity_completeness_pct)::numeric, 1)'),
      Arel.sql('round(avg(account_completeness_pct)::numeric, 1)'),
      Arel.sql('count(*)')
    ).map do |key, avg_opp, avg_acc, count|
      {
        key: key, avg_opportunity_completeness: avg_opp&.to_f, avg_account_completeness: avg_acc&.to_f, count: count
      }
    end.sort_by { |row| -row[:count] }
  end

  def opportunities_breakdown(column)
    group_count(filtered_opportunities, column)
  end

  # "Ingresos mensuales declarados" trae ~60 valores exactos distintos (el
  # cliente escribe la cifra a mano) — ilegible como tabla plana. Se agrupa
  # en rangos fijos de salario (COP) en vez de por valor exacto.
  INCOME_RANGES = [
    (0...2_000_000),
    (2_000_000...4_000_000),
    (4_000_000...6_000_000),
    (6_000_000...8_000_000),
    (8_000_000...10_000_000),
    (10_000_000...15_000_000),
    (15_000_000...20_000_000),
    (20_000_000...30_000_000),
    (30_000_000...Float::INFINITY)
  ].freeze

  def opportunities_by_monthly_income_range
    incomes = filtered_opportunities.where.not(monthly_income: nil).pluck(:monthly_income).filter_map { |v| Integer(v, exception: false) }
    total = incomes.size.to_f

    INCOME_RANGES.map do |range|
      count = incomes.count { |value| range.cover?(value) }
      { key: income_range_label(range), count: count, pct: pct(count, total) }
    end
  end

  def stage_cross(dimension_column)
    opportunities = filtered_opportunities.where.not(stage: nil).where.not(dimension_column => nil)
    counts = opportunities.group(:stage, dimension_column).count
    stages = counts.keys.map(&:first).uniq
    dimensions = counts.keys.map(&:last).uniq

    {
      stages: stages,
      dimensions: dimensions,
      matrix: stages.map { |stage| dimensions.map { |dimension| counts[[stage, dimension]] || 0 } }
    }
  end

  def closing_rate_by_city
    opportunities = filtered_opportunities.where.not(city: nil)
    won_salesforce_ids = account.mazda_orders.where.not(opportunity_salesforce_id: nil).distinct.pluck(:opportunity_salesforce_id).to_set

    rows = opportunities.group(:city).pluck(:city, Arel.sql('array_agg(salesforce_id)')).map do |city, ids|
      total = ids.size
      won = ids.count { |id| won_salesforce_ids.include?(id) }
      { city: city, opportunities_count: total, won_count: won, closing_rate_pct: pct(won, total.to_f) }
    end
    rows.sort_by { |row| -row[:opportunities_count] }
  end

  # "Etapa" (stage) es el estado real de la oportunidad en Salesforce
  # (Cotización/Facturación/Cerrada perdida/Pedido...) — no asumir de
  # antemano cuáles existen: se listan todas las que haya en el rango/
  # filtros seleccionados, ordenadas por frecuencia, y el usuario filtra.
  def advisor_funnel
    opportunities = filtered_opportunities
    won_salesforce_ids = account.mazda_orders.where.not(opportunity_salesforce_id: nil).distinct.pluck(:opportunity_salesforce_id).to_set
    stage_order = opportunities.where.not(stage: nil).group(:stage).count.sort_by { |_stage, count| -count }.map(&:first)
    stage_counts = opportunities.where.not(stage: nil).group(:advisor_name_normalized, :stage).count
    city_counts = opportunities.where.not(city: nil).group(:advisor_name_normalized, :city).count

    rows = opportunities.group(:advisor_name_normalized).pluck(
      :advisor_name_normalized,
      Arel.sql('array_agg(salesforce_id)'),
      Arel.sql('round(avg(opportunity_completeness_pct)::numeric, 1)'),
      Arel.sql('round(avg(account_completeness_pct)::numeric, 1)')
    ).map do |advisor_key, ids, avg_opp_completeness, avg_acc_completeness|
      total = ids.size
      won = ids.count { |id| won_salesforce_ids.include?(id) }
      _, top_city = city_counts.select { |(advisor, _city), _count| advisor == advisor_key }
                               .max_by { |_key, count| count }&.first

      {
        advisor: display_name_for(advisor_key),
        advisor_key: advisor_key,
        city: top_city,
        opportunities_count: total,
        won_count: won,
        closing_rate_pct: pct(won, total.to_f),
        avg_opportunity_completeness: avg_opp_completeness&.to_f,
        avg_account_completeness: avg_acc_completeness&.to_f,
        stage_breakdown: stage_order.index_with { |stage| stage_counts[[advisor_key, stage]] || 0 }
      }
    end
    rows.sort_by { |row| -row[:opportunities_count] }
  end

  # Por asesor: oportunidades, pedidos generados y en qué estado está cada
  # uno de esos pedidos (Radicado/Enviado/Facturado/Matrícula/Alistamiento/
  # Entrega/Cerrado) — pedido explícito del usuario para comparar asesores.
  def advisor_comparison
    orders = filtered_orders
    opportunities = filtered_opportunities

    opportunity_counts = opportunities.group(:advisor_name_normalized).count
    status_counts = orders.group(:advisor_name_normalized, :status).count
    advisor_keys = (opportunity_counts.keys + status_counts.keys.map(&:first)).uniq

    rows = advisor_keys.map do |advisor_key|
      status_breakdown = STATUS_ORDER.index_with { |status| status_counts[[advisor_key, status]] || 0 }

      {
        advisor: display_name_for(advisor_key),
        advisor_key: advisor_key,
        opportunities_count: opportunity_counts[advisor_key] || 0,
        orders_count: status_breakdown.values.sum,
        status_breakdown: status_breakdown
      }
    end
    rows.sort_by { |row| -row[:orders_count] }
  end

  # No usa STATUS_ORDER por conteo: muestra el flujo completo del pedido,
  # incluyendo estados en 0 en el rango/filtros seleccionados.
  def orders_by_status
    counts = filtered_orders.group(:status).count
    total = counts.values.sum.to_f
    STATUS_ORDER.map { |status| { key: status, count: counts[status] || 0, pct: pct(counts[status] || 0, total) } }
  end

  def anomalies
    account.mazda_data_quality_flags.order(detected_at: :desc)
  end

  # Detalle crudo detrás de cualquier estadística: clic en una fila de una
  # tabla del reporte, mismos filtros globales aplicados + la(s) dimensión(es)
  # de esa fila. `dimensions` es { columna => valor }, validado contra
  # DRILLDOWN_COLUMNS para no aceptar nombres de columna arbitrarios.
  # `scope` solo aplica a source: 'orders' y debe ser siempre el mismo que
  # generó el número en el que se hizo clic (:all/:delivered) — si no, el
  # detalle no coincide con la tarjeta porque cada scope filtra el rango de
  # fechas por una columna distinta (order_date/delivery_date). Para
  # 'opportunities'/'invoices' se ignora: cada una tiene su propia fecha
  # (created_at_sf/purchase_date) sin variantes de scope.
  def drilldown(source:, dimensions: {}, scope: 'all')
    allowed = DRILLDOWN_COLUMNS.fetch(source) { raise ArgumentError, "unknown drilldown source: #{source}" }
    relation = case source
               when 'opportunities' then filtered_opportunities
               when 'invoices' then filtered_invoices
               else scoped_orders(scope.to_sym)
               end

    dimensions.each do |column, value|
      # "monthly_income_range" es una dimensión sintética del frontend (la
      # fila de la tabla de rangos de ingreso, ver opportunities_by_monthly_income_range):
      # su "valor" es la etiqueta formateada ("Más de $30.000.000"), no el
      # dato crudo de monthly_income, así que no se puede filtrar por
      # igualdad — hay que reconstruir el rango numérico desde la etiqueta.
      if column.to_s == 'monthly_income_range'
        relation = apply_income_range_filter(relation, value)
        next
      end

      raise ArgumentError, "unknown drilldown column: #{column}" unless allowed.include?(column.to_s)

      relation = relation.where(column => value)
    end

    relation.limit(1000).map { |record| record.attributes.slice(*allowed) }
  end

  def filter_options
    {
      city: distinct_values(account.mazda_orders, :city),
      advisor: advisor_filter_options,
      line: distinct_values(account.mazda_orders, :line),
      product: distinct_values(account.mazda_orders, :product_name),
      opportunity_type: distinct_values(account.mazda_opportunities, :opportunity_type),
      origin: distinct_values(account.mazda_opportunities, :source),
      stage: distinct_values(account.mazda_opportunities, :stage),
      temperature: distinct_values(account.mazda_opportunities, :temperature),
      status: distinct_values(account.mazda_orders, :status)
    }
  end

  private

  attr_reader :account, :params

  def date_range
    since_date = params[:since].presence && Date.parse(params[:since])
    until_date = params[:until].presence && Date.parse(params[:until])
    return nil if since_date.blank? || until_date.blank?

    since_date..until_date
  rescue ArgumentError
    nil
  end

  def comparison_range
    range = date_range
    return nil if range.blank? || params[:compare].blank? || params[:compare] == 'none'

    length = (range.last - range.first).to_i + 1
    if params[:compare] == 'previous_year'
      (range.first - 1.year)..(range.last - 1.year)
    else
      (range.first - length.days)..(range.first - 1.day)
    end
  end

  def filtered_orders(range = date_range, date_column: :order_date)
    relation = account.mazda_orders
    relation = relation.where(date_column => range) if range.present?
    apply_filters(relation, ORDER_FILTER_COLUMNS)
  end

  # "Facturación al público" y "Vehículos entregados" en el dashboard de
  # Salesforce de referencia filtran el rango de fechas por la fecha propia
  # de cada evento (cierre / entrega), no por la fecha del pedido original
  # — un pedido radicado en octubre que se entrega en noviembre cuenta como
  # "entregado en noviembre", sin importar cuándo se creó el pedido.
  # Verificado contra datos reales: filtrar por delivery_date da 152 vs. el
  # 153 real de Salesforce; filtrar por order_date + delivery_date (como
  # estaba antes) daba solo 15 — un error de cruce de fechas, no de datos.
  def scoped_orders(scope)
    case scope
    when :delivered then filtered_orders(date_range, date_column: :delivery_date)
    else filtered_orders
    end
  end

  def filtered_opportunities(range = date_range)
    relation = account.mazda_opportunities
    relation = relation.where(created_at_sf: range) if range.present?
    apply_filters(relation, OPPORTUNITY_FILTER_COLUMNS)
  end

  INVOICE_FILTER_COLUMNS = { advisor: :advisor_name_normalized, line: :line }.freeze

  # "Facturación al público" real viene de la tabla de Facturas de
  # Salesforce (Mazda::InvoicesImporter), no de un proxy sobre mazda_orders
  # — un pedido puede cerrarse en un mes y facturarse de verdad en otro, y
  # una factura puede anularse (nota crédito), algo que closing_date no
  # puede representar. Ver public_sale_count en MazdaInvoice: se suma, no
  # se cuenta.
  def filtered_invoices(range = date_range)
    relation = account.mazda_invoices
    relation = relation.where(purchase_date: range.first.beginning_of_day..range.last.end_of_day) if range.present?
    apply_filters(relation, INVOICE_FILTER_COLUMNS)
  end

  def apply_filters(relation, filter_columns)
    filter_columns.each do |param_key, column|
      values = Array(params[param_key]).reject(&:blank?)
      relation = relation.where(column => values) if values.present?
    end
    relation
  end

  def group_count(relation, column)
    total = relation.count.to_f
    relation.where.not(column => nil).group(column).count
            .map { |key, count| { key: key, count: count, pct: pct(count, total) } }
            .sort_by { |row| -row[:count] }
  end

  # Como group_count, pero SUMA sum_column en vez de contar filas — para
  # métricas donde una fila puede valer -1 (ver public_sale_count en
  # MazdaInvoice: notas crédito), así que contar filas sobrestima el neto.
  def group_sum(relation, group_column, sum_column)
    sums = relation.where.not(group_column => nil).group(group_column).sum(sum_column)
    total = sums.values.sum.to_f
    sums.map { |key, sum| { key: key, count: sum, pct: pct(sum, total) } }
        .sort_by { |row| -row[:count] }
  end

  # .average devuelve BigDecimal, que Rails serializa a JSON como string
  # ("99.2" en vez de 99.2) — rompe cualquier suma/promedio hecho en el
  # frontend (ver bug de "NaN%" en los totales de las tablas).
  def avg(relation, column)
    value = relation.average(column)
    value&.round(1)&.to_f
  end

  def ratio_pct(relation, column)
    yes = relation.where(column => 'Si').count
    total = relation.where(column => %w[Si No]).count
    pct(yes, total.to_f)
  end

  def pct(count, total)
    return 0.0 if total.zero?

    ((count / total) * 100).round(1)
  end

  def distinct_values(relation, column)
    relation.where.not(column => nil).distinct.order(column).pluck(column)
  end

  def income_range_label(range)
    min_label = format_cop(range.begin)
    return "Más de #{min_label}" if range.end == Float::INFINITY

    "#{min_label} - #{format_cop(range.end - 1)}"
  end

  def format_cop(value)
    "$#{value.to_s.reverse.gsub(/(\d{3})(?=\d)/, '\1.').reverse}"
  end

  def apply_income_range_filter(relation, label)
    range = INCOME_RANGES.find { |r| income_range_label(r) == label }
    raise ArgumentError, "unknown monthly_income_range: #{label}" if range.nil?

    relation = relation.where("NULLIF(monthly_income, '')::bigint >= ?", range.begin)
    return relation if range.end == Float::INFINITY

    relation.where('NULLIF(monthly_income, \'\')::bigint < ?', range.end)
  end

  def ordered_lines(orders)
    present = orders.where.not(line: nil).distinct.pluck(:line)
    known = LINE_ORDER & present
    unknown = (present - LINE_ORDER).sort
    known + unknown
  end

  # id = advisor_name_normalized (lo que se filtra en el backend), name = un
  # nombre legible cualquiera de los dos exports para mostrar en el dropdown.
  def advisor_filter_options
    advisor_display_names.sort.map { |normalized, display_name| { id: normalized, name: display_name } }
  end

  def display_name_for(advisor_key)
    return '(Sin asesor)' if advisor_key.nil?

    advisor_display_names[advisor_key] || advisor_key
  end

  def advisor_display_names
    @advisor_display_names ||= (
      account.mazda_orders.where.not(advisor_name_normalized: nil).pluck(:advisor_name_normalized, :advisor_name) +
      account.mazda_opportunities.where.not(advisor_name_normalized: nil).pluck(:advisor_name_normalized, :advisor_name) +
      account.mazda_invoices.where.not(advisor_name_normalized: nil).pluck(:advisor_name_normalized, :advisor_name)
    ).to_h
  end
end
