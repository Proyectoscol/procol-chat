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
  # line filtra por product_line: mismo espacio de valores que mazda_orders.line
  # (verificado: los 9 valores son idénticos) — sin esto, el filtro global de
  # "Línea" no tenía ningún efecto sobre todo el bloque de Oportunidades
  # (embudo, etapas, completitud, cierre por ciudad, etc.), aunque la UI
  # mostraba el filtro activo como si aplicara en todas partes.
  OPPORTUNITY_FILTER_COLUMNS = {
    city: :city, advisor: :advisor_name_normalized, line: :product_line, opportunity_type: :opportunity_type,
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

  # Tope de filas del detalle. Cubre de sobra cualquier alerta real (la
  # mayor hoy son 1.040 pedidos sin póliza); por encima, la tabla HTML sin
  # virtualizar se vuelve lenta y el export es la salida natural.
  DRILLDOWN_LIMIT = 5000

  DRILLDOWN_COLUMNS = {
    'orders' => %w[
      salesforce_id opportunity_salesforce_id dealer branch city advisor_name order_number account_name order_date
      status line version_code product_name option model_year color list_price unit_price discount_pct total_price
      credit_approved bank trade_in delivery_date closing_date commercial_actions campaign_origin soat_insurer
      policy_insurer delivery_duration advisor_name_normalized delivery_video_sent policy_registered registration_status
    ].freeze,
    'opportunities' => %w[
      salesforce_id account_name opportunity_name product_line opportunity_type stage source close_date
      account_created_at account_completeness_pct opportunity_completeness_pct temperature dealer_code branch city
      created_at_sf advisor_name quoting_other_brand vehicle_use who_uses_vehicle marital_status occupation
      monthly_income advisor_name_normalized
    ].freeze,
    'leads' => %w[
      salesforce_id created_at_sf branch account_name source origin sub_origin models_of_interest temperature
      status last_followup_at loss_reason campaign time_to_first_contact_min effective_sale model_fill_pct
      advisor_name advisor_name_normalized
    ].freeze,
    'invoices' => %w[
      salesforce_id invoice_reference dealer branch billed_to_name asset_name vin version_code option model_year
      color purchase_date_mcol offer_reference subtotal total_invoiced replaces_invoice_name public_sale_count
      order_identifier advisor_name advisor_name_normalized agreement_name line purchase_date
    ].freeze
  }.freeze

  # Código SAP -> nombre descriptivo, tomado de "Lista de precios Noviembre
  # 2026" (fuente: lista oficial de precios de Mazda, columna "VERSION SAP";
  # precios deliberadamente NO incluidos aquí, solo el código y el nombre).
  # Usado para traducir el dimensions['version'] crudo que trae
  # "Pedidos pendientes x confirmar" (ver snapshot_extract.py del lado del
  # programa de escritorio) a algo legible, y para poder filtrar por Versión.
  VERSION_SAP_NAMES = {
    'DNFTLA2' => 'MAZDA 2 HB F/L 1.5 AT TOURING IPM VI',
    'DNFTLA3' => 'MAZDA 2 HB F/L 1.5 AT GRAND TOURING IPM VI',
    'DNFTLA4' => 'MAZDA 2 HB F/L 1.5 AT GRAND TOURING LX IPM VI',
    'DNJMLAA' => 'MAZDA 2 HB 2,0 1.5 AT GRAND TOURING LX IPM VI CARBON',
    'DNFRLAA' => 'MAZDA 2 SDN F/L 1.5 AT TOURING IPM VI',
    'DNFRLAB' => 'MAZDA 2 SDN F/L 1.5 AT GRAND TOURING IPM VI',
    'DNFRLAC' => 'MAZDA 2 SDN F/L 1.5 AT GRAND TOURING LX IPM VI',
    'BJEPLAA' => 'MAZDA 3 SDN TOURING AT 2,0 HIBRIDO IPM3',
    'BJERLAA' => 'MAZDA 3 SDN GRAND TOURING 2,0 HIBRIDO IPM3',
    'BJETLAA' => 'MAZDA 3 SDN GRAND TOURING AT CARBON ED LX 2,5 IPM3',
    'DNBPLAD' => 'MAZDA CX-30 2.0 4x2 S',
    'DNBPLAC' => 'MAZDA CX-30 4x2 TOURING AT 2.0 IPM3',
    'DSVPLAA' => 'MAZDA CX-30 2,0 TOURING MHEV NSR',
    'DNBSLAD' => 'MAZDA CX-30 2,0 GRAND TOURING MHEV IPM3',
    'DNBSLAE' => 'MAZDA CX-30 GRAND TOURING LX MHEV AT 2.0L 4X2 IPM3',
    'DNCALAB' => 'MAZDA CX-30 GRAND TOURING LX CARBON EDITION AT 2.5L AWD',
    'KGTCLAH' => 'MAZDA CX-5 2.0 TOURING AT 4x2',
    'KGTMLAA' => 'MAZDA CX-5 2.5 GRAND TOURING AT 4x2',
    'KNMALAG' => 'MAZDA CX-5 2.5L TOURING MHEV',
    'KNMBLAA' => 'MAZDA CX-5 2.5L GRAND TOURING MHEV 4x2',
    'KNMDLA1' => 'MAZDA CX-5 2.5L GRAND TOURING MHEV AWD',
    'KNMDLA2' => 'MAZDA CX-5 2.5L GRAND TOURING LX MHEV AWD',
    'VH47LAA' => 'MAZDA CX-50 2.5 TOURING AWD',
    'VH47LAB' => 'MAZDA CX-50 2.5 GRAND TOURING AWD',
    'VH48LAA' => 'MAZDA CX-50 2.5 GRAND TOURING SIGNATURE',
    'KDMKLA4' => 'MAZDA CX-90 GRAND TOURING SIGNATURE MHEV 8 PUESTOS',
    'KMPDLBC' => 'MAZDA CX-90 GRAND TOURING SIGNATURE MHEV IPM2',
    'KMGALBH' => 'MAZDA CX-60 GRAND TOURING SIGNATURE MHEV IPM2',
    'KMFVLAJ' => 'MAZDA CX-60 GRAND TOURING SIGNATURE MHEV ENCHUFABLE',
    'NH8BLAF' => 'MX-5 2,0 AT IPM8'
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

  # clave de salida -> nombre de la métrica en mazda_report_snapshots
  # (las define report_registry.py del lado del programa de escritorio).
  EVOLUCION_METRICS = {
    leads: 'count',
    leads_venta_efectiva: 'leads_venta_efectiva',
    efectividad_pct: 'efectividad_pct',
    pct_ganados: 'pct_ganados',
    pct_perdidos: 'pct_perdidos',
    pct_llenado_modelo_leads: 'pct_llenado_modelo_leads',
    tiempo_promedio_primer_contacto_min: 'tiempo_promedio_primer_contacto_min'
  }.freeze

  # Las dos métricas que son conteos enteros; el resto son porcentajes o
  # promedios con decimales.
  EVOLUCION_COUNT_KEYS = %i[leads leads_venta_efectiva].freeze

  # Salesforce usa "Cerrada ganada"/"Cerrada perdida"; todo lo demás sigue
  # vivo. Se compara por prefijo para no listar cada variante.
  CLOSED_STAGES = ['Cerrada ganada', 'Cerrada perdida'].freeze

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
               when 'opportunities' then scoped_opportunities(scope.to_sym)
               when 'leads' then scoped_leads(scope.to_sym)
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

    # Se devuelve también el total real: antes se cortaba en 1000 filas sin
    # avisar, así que una alerta de "1.040 sin póliza" abría 1.000 registros
    # y nada en la pantalla decía que faltaban 40.
    { rows: relation.limit(DRILLDOWN_LIMIT).map { |record| record.attributes.slice(*allowed) },
      total: relation.count,
      limit: DRILLDOWN_LIMIT }
  end

  # --- Dashboard gerencial por tarjetas ---
  #
  # Cada tarjeta trae su valor, su desglose por la unidad organizacional
  # inmediatamente inferior al filtro activo, y (cuando aplica) una alerta
  # que apunta a un scope de drilldown concreto, para poder abrir justo los
  # registros que la originan sin armar el filtro a mano.
  #
  # `basis` distingue las tarjetas de periodo (responden al rango de fechas)
  # de las de estado actual ("pedidos abiertos hoy" no es "pedidos creados
  # en el mes"). El frontend lo marca para que no se lean como lo mismo.
  def dashboard_cards
    [
      registrations_card, deliveries_card, leads_card, orders_card, open_orders_card,
      open_opportunities_card, invoices_card, opportunities_card,
      completeness_card, insurance_card, closing_days_card, msi_card
    ].compact
  end

  # Jerarquía real del dato: Colautos -> ciudad -> asesor. `branch` ES la
  # ciudad ("Colautos (Pereira)") y no existe equipo comercial en ninguna
  # fuente, así que no hay más niveles que estos.
  def breakdown_level
    return :none if filter_values(:advisor).any?
    return :advisor if filter_values(:city).any?

    :city
  end

  # Migas de pan del nivel actual, para que el frontend no tenga que
  # reconstruirlas a partir de los filtros.
  def dashboard_breadcrumb
    crumbs = [{ level: 'root', label: account.name, value: nil }]
    cities = filter_values(:city)
    advisors = filter_values(:advisor)
    crumbs << { level: 'city', label: cities.join(', '), value: cities } if cities.any?
    crumbs << { level: 'advisor', label: advisors.map { |a| display_name_for(a) }.join(', '), value: advisors } if advisors.any?
    crumbs
  end

  # --- Comparador de asesores ---
  #
  # Mismos indicadores que las tarjetas, pero una fila por asesor, para
  # poder comparar varios a la vez sin entrar y salir del informe de cada
  # uno. `direction` dice hacia dónde es bueno cada indicador: el mejor de
  # días de cierre es el menor, no el mayor.
  SCOREBOARD_INDICATORS = [
    # Mismo orden que las tarjetas de Resumen (ver dashboard_cards): pasar de
    # una vista a otra no debe obligar a volver a buscar cada indicador.
    { key: 'registrations', format: 'count', direction: 'higher_better' },
    { key: 'deliveries', format: 'count', direction: 'higher_better' },
    { key: 'leads', format: 'count', direction: 'higher_better' },
    { key: 'orders', format: 'count', direction: 'higher_better' },
    { key: 'open_orders', format: 'count', direction: 'lower_better' },
    { key: 'open_opportunities', format: 'count', direction: 'higher_better' },
    { key: 'invoices', format: 'count', direction: 'higher_better' },
    { key: 'opportunities', format: 'count', direction: 'higher_better' },
    { key: 'completeness', format: 'percent', direction: 'higher_better' },
    { key: 'insurance', format: 'percent', direction: 'higher_better' },
    { key: 'closing_days', format: 'decimal', direction: 'lower_better' },
    { key: 'msi', format: 'decimal', direction: 'higher_better' }
  ].freeze

  def advisor_scoreboard
    values = scoreboard_values
    keys = values.values.flat_map(&:keys).uniq
    rows = keys.map { |key| { advisor_key: key, advisor: display_name_for(key), values: values.transform_values { |v| v[key] } } }

    { indicators: SCOREBOARD_INDICATORS,
      rows: rows.sort_by { |row| -(row[:values]['orders'] || 0) },
      team: scoreboard_team(values, rows.size) }
  end

  # --- Informes "en vivo" scrapeados de Salesforce (mazda_report_snapshots) ---
  #
  # A diferencia de todo lo demás en esta clase (que filtra por rango de
  # fechas / asesor / ciudad sobre mazda_orders/opportunities/invoices),
  # estos 5 leen el snapshot MÁS RECIENTE de cada combinación de
  # dimensiones (ver MazdaReportSnapshot#latest_per_dimension) — no
  # aceptan los mismos filtros, porque son totales que Salesforce ya
  # pre-calculó para el rango completo de la última corrida del programa
  # de escritorio, no filas individuales que se puedan recortar aquí.

  def msi_nps_ranking
    rows = account.mazda_report_snapshots.latest_per_dimension('msi_nps')
                  .select { |r| city_matches?(r.dimensions['sucursal']) && advisor_matches?(r.dimensions['asesor']) }
    rows.group_by { |r| [r.dimensions['sucursal'], r.dimensions['asesor']] }.map do |(sucursal, asesor), entries|
      by_metric = entries.index_by(&:metric)
      { sucursal: sucursal, asesor: asesor, nps: by_metric['nps']&.value&.to_f, msi: by_metric['msi']&.value&.to_f }
    end.sort_by { |row| -(row[:msi] || 0) }
  end

  def backlog_matrix
    rows = account.mazda_report_snapshots.latest_per_dimension('backlog_x_linea_y_sucursal')
                  .select { |r| city_matches?(r.dimensions['sucursal']) && line_matches?(r.dimensions['linea']) }
    sucursales = rows.filter_map { |r| r.dimensions['sucursal'] }.uniq.sort
    by_linea = rows.group_by { |r| r.dimensions['linea'] }

    matrix_rows = by_linea.keys.compact.sort.map do |linea|
      values = sucursales.index_with { |suc| by_linea[linea].find { |r| r.dimensions['sucursal'] == suc }&.value.to_f }
      { linea: linea, values: values, total: values.values.sum }
    end
    { sucursales: sucursales, rows: matrix_rows.sort_by { |row| -row[:total] } }
  end

  # "version" en el snapshot es un código SAP interno (ej. "KNMDLA2"), no el
  # nombre descriptivo que usa el filtro de Versión — se traduce con
  # VERSION_SAP_NAMES (tomada de la lista de precios oficial de Mazda) antes
  # de mostrar y de comparar contra el filtro.
  def pedidos_pendientes_ranking
    rows = account.mazda_report_snapshots.latest_per_dimension('pedidos_pendientes_confirmar')
                  .select { |r| advisor_matches?(r.dimensions['asesor']) && version_matches?(r.dimensions['version']) }
    total = rows.sum { |r| r.value.to_f }
    rows.map do |r|
      version_label = VERSION_SAP_NAMES[r.dimensions['version']] || r.dimensions['version']
      { key: "#{r.dimensions['asesor']} - #{version_label}", count: r.value.to_f, pct: pct(r.value.to_f, total) }
    end.sort_by { |row| -row[:count] }
  end

  # A diferencia del resto de informes en vivo (un solo valor por fila, un
  # ranking), este trae 7 métricas distintas por cada par asesor/mes — se
  # devuelve una fila por par con todas las métricas, no un ranking.
  #
  # El informe tiene un tercer nivel de agrupación ("¿Calcular gestión
  # tiempo concesionario?") que en los datos reales viene siempre en "Si"
  # (el propio informe excluye lo demás), así que la hoja del árbol de
  # Salesforce coincide exactamente con el subtotal de asesor+mes y no hay
  # nada que agregar aquí. Verificado contra la captura real del
  # 2026-12-18: factMap["0!T"], ["0_0!T"] y ["0_0_0!T"] traen los mismos 7
  # agregados. Importa porque los porcentajes NO se podrían sumar si ese
  # nivel llegara a partir un par en dos.
  #
  # Los porcentajes ya vienen en escala 0-100 desde Salesforce.
  def evolucion_asesor_mes
    rows = account.mazda_report_snapshots.latest_per_dimension('evolucion_asesor_mes')
                  .select { |r| advisor_matches?(r.dimensions['asesor']) }

    grouped = rows.group_by { |r| [r.dimensions['asesor'], r.dimensions['mes']] }
    result = grouped.map { |(asesor, mes), entries| evolucion_row(asesor, mes, entries) }
    result.sort_by { |row| [-mes_sort_key(row[:mes]), -(row[:leads_venta_efectiva] || 0)] }
  end

  def acumulado_oportunidades_3_meses
    snapshot_dia_series('acumulado_oportunidades_3_meses')
  end

  def acumulado_facturacion_3_meses
    snapshot_dia_series('acumulado_facturacion_3_meses')
  end

  # Fecha/hora real de la última corrida del programa de escritorio — para
  # que la pestaña "Salesforce en vivo" avise claramente de cuándo son
  # estos datos, ya que no responden al rango de fechas elegido arriba.
  def live_run_at
    account.mazda_report_snapshots
           .where(report_key: %w[msi_nps backlog_x_linea_y_sucursal pedidos_pendientes_confirmar
                                 acumulado_oportunidades_3_meses acumulado_facturacion_3_meses
                                 evolucion_asesor_mes])
           .maximum(:run_at)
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

  def display_name_for(advisor_key)
    return '(Sin asesor)' if advisor_key.nil?

    advisor_display_names[advisor_key] || advisor_key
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
  # Scopes con nombre que usan tanto las tarjetas del dashboard como el
  # drilldown: al hacer clic en la alerta "17 con más de 3 meses" se abre
  # exactamente ese subconjunto, sin que el frontend arme el filtro.
  # El detalle de "oportunidades abiertas" tiene que abrir las abiertas, no
  # todas: antes la tarjeta decía 2.880 y el clic mostraba 8.378.
  def scoped_opportunities(scope)
    scope == :open ? filtered_opportunities.where.not(stage: CLOSED_STAGES) : filtered_opportunities
  end

  def scoped_leads(scope)
    scope == :prospecting ? filtered_leads.where(status: 'En prospección') : filtered_leads
  end

  def scoped_orders(scope)
    case scope
    when :delivered then filtered_orders(date_range, date_column: :delivery_date)
    when :delivered_without_video then scoped_orders(:delivered).where(delivery_video_sent: false)
    when :delivered_without_policy then scoped_orders(:delivered).where(policy_registered: false)
    when :open then open_orders
    when :open_stale then open_orders.where(order_date: ...3.months.ago.to_date)
    when :closed then filtered_orders.where.not(closing_date: nil).where.not(order_date: nil)
    when :registered then filtered_orders.where(registration_status: 'Matriculado')
    when :registration_requested then filtered_orders.where(registration_status: 'Solicitado')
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
  LEAD_FILTER_COLUMNS = { advisor: :advisor_name_normalized }.freeze

  def filtered_leads(range = date_range)
    relation = account.mazda_leads
    relation = relation.where(created_at_sf: range.first.beginning_of_day..range.last.end_of_day) if range.present?
    relation = apply_filters(relation, LEAD_FILTER_COLUMNS)
    apply_lead_city_filter(relation)
  end

  def apply_lead_city_filter(relation)
    cities = filter_values(:city)
    return relation if cities.blank?

    relation.where(cities.map { 'branch ILIKE ?' }.join(' OR '), *cities.map { |city| "%#{city}%" })
  end

  def filtered_invoices(range = date_range)
    relation = account.mazda_invoices
    relation = relation.where(purchase_date: range.first.beginning_of_day..range.last.end_of_day) if range.present?
    relation = apply_filters(relation, INVOICE_FILTER_COLUMNS)
    relation = apply_invoice_city_filter(relation)
    apply_invoice_version_filter(relation)
  end

  # mazda_invoices no tiene product_name, solo version_code (código SAP
  # crudo) — igual que mazda_orders (ver product_name_to_version_codes),
  # así que el filtro de "Versión" se traduce al mismo código antes de
  # filtrar. Antes de este fix, el filtro de Versión no tenía ningún efecto
  # sobre "Facturación al público".
  def apply_invoice_version_filter(relation)
    products = Array(params[:product]).reject(&:blank?)
    return relation if products.blank?

    codes = products.flat_map { |product| product_name_to_version_codes[product] || [] }
    relation.where(version_code: codes)
  end

  # mazda_invoices no tiene columna city (a diferencia de mazda_orders/
  # mazda_opportunities) — el filtro de ciudad se quedaba sin aplicar aquí
  # y "Facturación al público por asesor" mostraba asesores de TODAS las
  # ciudades aunque se filtrara por una sola. La ciudad real vive dentro de
  # "branch" ("Colautos (Armenia)"), igual que "sucursal" en los snapshots
  # (ver city_matches?), así que se matchea igual: substring, no igualdad.
  def apply_invoice_city_filter(relation)
    cities = Array(params[:city]).reject(&:blank?)
    return relation if cities.blank?

    relation.where(cities.map { 'branch ILIKE ?' }.join(' OR '), *cities.map { |city| "%#{city}%" })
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

  # --- Match de filtros contra dimensiones del snapshot (texto, no FK) ---
  #
  # Los snapshots guardan el nombre/código tal cual lo trae Salesforce, no
  # la clave normalizada que usan los filtros de mazda_orders/opportunities
  # — cada helper hace la traducción mínima necesaria para ese caso
  # específico (ver validación real hecha antes de construir esto: línea
  # coincide 100% exacto, ciudad y asesor necesitan normalizar, versión
  # necesita el diccionario VERSION_SAP_NAMES).

  # "sucursal" viene como "Colautos (Armenia)"; el filtro usa solo "Armenia".
  def city_matches?(sucursal)
    values = Array(params[:city]).reject(&:blank?)
    return true if values.blank? || sucursal.blank?

    values.any? { |city| sucursal.include?(city) }
  end

  # El filtro de asesor manda advisor_name_normalized (clave), el snapshot
  # trae el nombre tal cual — se normaliza con la MISMA función que ya usa
  # el resto de la app (ver MazdaAdvisorNameNormalizable) antes de comparar.
  def advisor_matches?(asesor)
    values = Array(params[:advisor]).reject(&:blank?)
    return true if values.blank? || asesor.blank?

    values.include?(MazdaOrder.normalize_advisor_name_value(asesor))
  end

  def line_matches?(linea)
    values = Array(params[:line]).reject(&:blank?)
    return true if values.blank? || linea.blank?

    values.include?(linea)
  end

  # El filtro manda el nombre descriptivo completo (product_name, el mismo
  # que ve el usuario en el dropdown); el snapshot trae el código SAP crudo
  # — se compara por código, no por texto. ANTES comparaba el nombre contra
  # VERSION_SAP_NAMES normalizando puntuación/espacios, pero esa lista
  # (tomada a mano de la lista de precios oficial) no coincide en el orden
  # de palabras con el product_name real que exporta Salesforce para la
  # mayoría de versiones (verificado: solo 3 de 32 modelos reales
  # coincidían tras normalizar) — el filtro de Versión quedaba vacío en
  # silencio para casi cualquier selección real. product_name_to_version_codes
  # usa el cruce real y confirmado 1:1 de mazda_orders en vez de adivinar.
  def version_matches?(version_code)
    values = Array(params[:product]).reject(&:blank?)
    return true if values.blank? || version_code.blank?

    codes = values.flat_map { |value| product_name_to_version_codes[value] || [] }
    codes.include?(version_code)
  end

  # product_name -> [version_code] real, visto en mazda_orders — 1:1 en la
  # práctica, usado para traducir el filtro de "Versión" (que manda
  # product_name) al código SAP crudo que usan mazda_invoices.version_code
  # y los snapshots en vivo.
  def product_name_to_version_codes
    @product_name_to_version_codes ||= account.mazda_orders.where.not(product_name: nil).where.not(version_code: nil)
                                              .distinct.pluck(:product_name, :version_code)
                                              .group_by(&:first)
                                              .transform_values { |rows| rows.map(&:last) }
  end

  # {key, count, pct} por día del mes — misma forma que group_count, para
  # poder reusar MazdaBreakdownTable en el frontend sin un componente nuevo.
  def snapshot_dia_series(report_key)
    rows = account.mazda_report_snapshots.latest_per_dimension(report_key)
    total = rows.sum { |r| r.value.to_f }
    rows.map { |r| { key: r.dimensions['dia'], count: r.value.to_f, pct: pct(r.value.to_f, total) } }
        .sort_by { |row| row[:key].to_i }
  end

  # Se redondea aquí, no en el frontend: el resto del informe ya llega
  # redondeado desde el backend (ver pct) y la vista reusa el mismo fmtPct
  # para los porcentajes. Crudo, Salesforce manda 47.625 y 55.06756756.
  # --- Comparador de asesores (privado) ---

  # Una consulta agrupada por indicador, no una por asesor: con 31 asesores
  # lo segundo serían 279 consultas.
  def scoreboard_values
    delivered = delivered_orders
    delivered_counts = count_by_advisor(delivered)

    scoreboard_counts(delivered_counts).merge(
      'completeness' => round_values(avg_by_advisor(filtered_opportunities, :opportunity_completeness_pct)),
      'insurance' => insurance_pct_by_advisor(delivered, delivered_counts),
      'closing_days' => round_values(avg_by_advisor(scoped_orders(:closed), CLOSING_DAYS_EXPRESSION)),
      'msi' => msi_nps_ranking.to_h { |row| [MazdaOrder.normalize_advisor_name_value(row[:asesor]), row[:msi]&.round(1)] }
    )
  end

  def scoreboard_counts(delivered_counts)
    {
      'orders' => count_by_advisor(filtered_orders),
      'registrations' => count_by_advisor(filtered_orders.where(registration_status: 'Matriculado')),
      'deliveries' => delivered_counts,
      'leads' => count_by_advisor(filtered_leads),
      'invoices' => count_by_advisor(filtered_invoices),
      'opportunities' => count_by_advisor(filtered_opportunities),
      'open_orders' => count_by_advisor(open_orders),
      'open_opportunities' => count_by_advisor(filtered_opportunities.where.not(stage: CLOSED_STAGES))
    }
  end

  def count_by_advisor(relation)
    relation.where.not(advisor_name_normalized: nil).group(:advisor_name_normalized).count
  end

  def avg_by_advisor(relation, column)
    relation.where.not(advisor_name_normalized: nil).group(:advisor_name_normalized).average(column)
  end

  def round_values(hash)
    hash.transform_values { |value| value&.to_f&.round(1) }
  end

  def insurance_pct_by_advisor(delivered, delivered_counts)
    with_policy = count_by_advisor(delivered.where(policy_registered: true))
    delivered_counts.to_h { |key, total| [key, pct(with_policy.fetch(key, 0).to_f, total.to_f)] }
  end

  # Valor del equipo. Los conteos se promedian entre asesores; los
  # porcentajes y promedios se recalculan sobre todo el alcance, NO como
  # media de las medias de cada asesor — eso ignoraría que un asesor con 10
  # oportunidades pesa distinto que otro con 300.
  def scoreboard_team(values, advisor_count)
    return {} if advisor_count.zero?

    count_keys = SCOREBOARD_INDICATORS.select { |i| i[:format] == 'count' }.map { |i| i[:key] }
    averages = count_keys.index_with { |key| (values[key].values.sum.to_f / advisor_count).round(1) }
    averages.merge(scoreboard_team_rates(values['msi']))
  end

  def scoreboard_team_rates(msi_by_advisor)
    delivered = delivered_orders
    closed = filtered_orders.where.not(closing_date: nil).where.not(order_date: nil)
    msi_values = msi_by_advisor.values.compact

    {
      'completeness' => avg(filtered_opportunities, :opportunity_completeness_pct),
      'insurance' => pct(delivered.where(policy_registered: true).count.to_f, delivered.count.to_f),
      'closing_days' => closed.average(CLOSING_DAYS_EXPRESSION)&.to_f&.round(1),
      'msi' => msi_values.any? ? (msi_values.sum / msi_values.size).round(1) : nil
    }
  end

  # --- Tarjetas del dashboard (privado) ---

  def filter_values(key)
    Array(params[key]).reject(&:blank?)
  end

  # Pedidos abiertos: todo lo que no llegó a "Cerrado". Es estado actual, no
  # del rango — un pedido de hace 5 meses sigue abierto hoy.
  # Pedidos creados en el rango que siguen abiertos. Antes ignoraba la fecha
  # y se marcaba "hoy", lo que confundía: ya hay un selector de rango arriba,
  # y tener una tarjeta que no le hace caso hace dudar de todas las demás.
  def open_orders
    relation = account.mazda_orders.where.not(status: 'Cerrado')
    relation = relation.where(order_date: date_range) if date_range.present?
    apply_filters(relation, ORDER_FILTER_COLUMNS)
  end

  def delivered_orders
    scoped_orders(:delivered)
  end

  # Desglose de una relación por la unidad del nivel actual. `city_column`
  # existe porque las facturas no tienen columna `city`: guardan la sucursal
  # completa ("Colautos (Pereira)"), de la que se extrae la ciudad igual que
  # en el importador.
  def breakdown_for(relation, city_column: :city)
    case breakdown_level
    when :none then []
    when :advisor then grouped_breakdown(relation, :advisor_name_normalized) { |key| display_name_for(key) }
    else grouped_breakdown(relation, city_column) { |key| city_column == :city ? key : derive_city_label(key) }
    end
  end

  # Tope de filas por tarjeta: a nivel de ciudad son 3, pero al entrar a una
  # ciudad el desglose pasa a 31 asesores y la tarjeta crecería hasta romper
  # la altura uniforme de la cuadrícula. El resto se ve en el detalle.
  BREAKDOWN_LIMIT = 5

  # "-" es el marcador de vacío de Salesforce (lo traen sobre todo las
  # facturas sin sucursal); como fila de desglose no dice nada.
  BLANK_MARKER = '-'.freeze

  # Variante por promedio para los indicadores que no son conteos (días de
  # cierre). No se puede reusar grouped_breakdown: promediar ahí daría el
  # conteo de filas, no el valor medio de cada grupo.
  def averaged_breakdown(relation, expression)
    case breakdown_level
    when :none then []
    when :advisor then averaged_rows(relation, :advisor_name_normalized, expression) { |key| display_name_for(key) }
    else averaged_rows(relation, :city, expression) { |key| key }
    end
  end

  def averaged_rows(relation, column, expression)
    averages = relation.where.not(column => nil).group(column).average(expression)
    averages.reject { |key, _| key.to_s.strip == BLANK_MARKER }
            .map { |key, value| { label: yield(key), value: value.to_f.round(1), pct: nil } }
            .sort_by { |row| -row[:value] }
            .first(BREAKDOWN_LIMIT)
  end

  def grouped_breakdown(relation, column)
    counts = relation.where.not(column => nil).group(column).count
    total = counts.values.sum
    counts.reject { |key, _| key.to_s.strip == BLANK_MARKER }
          .map { |key, count| { label: yield(key), value: count, pct: pct(count.to_f, total.to_f) } }
          .sort_by { |row| -row[:value] }
          .first(BREAKDOWN_LIMIT)
  end

  def derive_city_label(branch)
    branch.to_s[/\(([^)]+)\)/, 1] || branch
  end

  # `direction` dice hacia dónde es bueno el indicador: en días de cierre más
  # es peor, así que la barra no puede leerse como "más largo = mejor".
  # order_date es `date` y closing_date `datetime`: restarlos da un interval,
  # así que hay que pasar por epoch para obtener días con decimales.
  CLOSING_DAYS_EXPRESSION = Arel.sql('EXTRACT(EPOCH FROM (closing_date - order_date)) / 86400.0')

  CARD_DEFAULTS = {
    format: 'count', context: nil, alert: nil, breakdown: [], detail: nil, direction: 'higher_better',
    snapshot_range: nil
  }.freeze

  def card(attributes)
    CARD_DEFAULTS.merge(attributes)
  end

  # Matrículas del rango. "Solicitado" no cuenta: es una matrícula pedida,
  # no hecha.
  def registrations_card
    relation = filtered_orders.where(registration_status: 'Matriculado')
    pending = filtered_orders.where(registration_status: 'Solicitado')
    card(key: 'registrations', value: relation.count, basis: 'period',
         breakdown: breakdown_for(relation),
         alert: { key: 'registration_requested', count: pending.count,
                  detail: { source: 'orders', scope: 'registration_requested' } },
         detail: { source: 'orders', scope: 'registered' })
  end

  # Oportunidades vivas: todo lo que no está cerrado. Estado actual, no del
  # rango, igual que "pedidos abiertos hoy".
  def open_opportunities_card
    relation = filtered_opportunities.where.not(stage: CLOSED_STAGES)
    card(key: 'open_opportunities', value: relation.count, basis: 'period',
         breakdown: breakdown_for(relation), detail: { source: 'opportunities', scope: 'open' })
  end

  # Leads del informe de interacción digital. El porcentaje de ganados es
  # sobre el total del rango, no sobre los cerrados: es la conversión real.
  def leads_card
    relation = filtered_leads
    total = relation.count
    won = relation.where(status: 'Ganada').count
    card(key: 'leads', value: total, basis: 'period',
         context: { key: 'leads_won', count: won, pct: pct(won.to_f, total.to_f) },
         breakdown: breakdown_for(relation, city_column: :branch),
         alert: { key: 'leads_prospecting', count: relation.where(status: 'En prospección').count,
                  detail: { source: 'leads', scope: 'prospecting' } },
         detail: { source: 'leads', scope: 'all' })
  end

  def orders_card
    relation = filtered_orders
    card(key: 'orders', value: relation.count, basis: 'period',
         breakdown: breakdown_for(relation), detail: { source: 'orders', scope: 'all' })
  end

  def open_orders_card
    relation = open_orders
    stale = relation.where(order_date: ...3.months.ago.to_date)
    card(key: 'open_orders', value: relation.count, basis: 'period',
         breakdown: breakdown_for(relation),
         alert: { key: 'stale', count: stale.count, detail: { source: 'orders', scope: 'open_stale' } },
         detail: { source: 'orders', scope: 'open' })
  end

  def deliveries_card
    relation = delivered_orders
    card(key: 'deliveries', value: relation.count, basis: 'period',
         context: { key: 'with_video', count: relation.where(delivery_video_sent: true).count },
         breakdown: breakdown_for(relation),
         alert: { key: 'without_video', count: relation.where(delivery_video_sent: false).count,
                  detail: { source: 'orders', scope: 'delivered_without_video' } },
         detail: { source: 'orders', scope: 'delivered' })
  end

  def invoices_card
    relation = filtered_invoices
    card(key: 'invoices', value: relation.count, basis: 'period',
         breakdown: breakdown_for(relation, city_column: :branch),
         detail: { source: 'invoices', scope: 'all' })
  end

  def opportunities_card
    relation = filtered_opportunities
    card(key: 'opportunities', value: relation.count, basis: 'period',
         breakdown: breakdown_for(relation), detail: { source: 'opportunities', scope: 'all' })
  end

  def completeness_card
    relation = filtered_opportunities
    card(key: 'completeness', value: avg(relation, :opportunity_completeness_pct), format: 'percent', basis: 'period',
         context: { key: 'opportunities_created', count: relation.count },
         breakdown: breakdown_for(relation), detail: { source: 'opportunities', scope: 'all' })
  end

  # Se mide sobre entregas, no sobre todos los pedidos: la póliza se registra
  # al entregar el vehículo.
  def insurance_card
    relation = delivered_orders
    total = relation.count
    with_policy = relation.where(policy_registered: true).count
    card(key: 'insurance', value: pct(with_policy.to_f, total.to_f), format: 'percent', basis: 'period',
         context: { key: 'with_policy', count: with_policy },
         breakdown: breakdown_for(relation.where(policy_registered: true)),
         alert: { key: 'without_policy', count: relation.where(policy_registered: false).count,
                  detail: { source: 'orders', scope: 'delivered_without_policy' } },
         detail: { source: 'orders', scope: 'delivered' })
  end

  # order_date es `date` y closing_date `datetime`: restarlos da un interval,
  # así que hay que pasar por epoch para obtener días con decimales.
  def closing_days_card
    relation = filtered_orders.where.not(closing_date: nil).where.not(order_date: nil)
    expression = CLOSING_DAYS_EXPRESSION
    average = relation.average(expression)
    return nil if average.nil?

    card(key: 'closing_days', value: average.to_f.round(1), format: 'decimal', basis: 'period',
         direction: 'lower_better', breakdown: averaged_breakdown(relation, expression),
         context: { key: 'orders_measured', count: relation.count },
         alert: { key: 'longest', count: relation.maximum(expression).to_f.round(1), detail: nil },
         detail: { source: 'orders', scope: 'closed' })
  end

  # Estado actual del snapshot: no responde al rango de fechas (ver
  # msi_nps_ranking). Se promedia por asesor sin ponderar porque el snapshot
  # no trae el número de encuestas de cada uno.
  # Ventana que Salesforce usó para calcular el MSI. No es el rango elegido
  # arriba y no hay forma de recortarlo: el snapshot solo trae asesor y
  # sucursal, sin dimensión de fecha.
  def msi_snapshot_range
    row = account.mazda_report_snapshots.where(report_key: 'msi_nps').order(run_at: :desc).first
    return nil if row.nil? || row.range_start.blank?

    { start: row.range_start, end: row.range_end }
  end

  def msi_card
    rows = msi_nps_ranking
    values = rows.filter_map { |row| row[:msi] }
    return nil if values.empty?

    # El desglose es siempre por asesor (el snapshot no trae otra dimensión
    # comparable), pero se omite al estar ya dentro de un asesor: repetir su
    # propio nombre bajo su propio MSI no aporta nada.
    breakdown = if breakdown_level == :none
                  []
                else
                  rows.first(BREAKDOWN_LIMIT).map { |row| { label: row[:asesor], value: row[:msi]&.round(1), pct: nil } }
                end

    nps_values = rows.filter_map { |row| row[:nps] }
    nps = nps_values.any? ? (nps_values.sum / nps_values.size).round(1) : nil

    card(key: 'msi', value: (values.sum / values.size).round(1), format: 'decimal', basis: 'current',
         context: { key: 'nps', count: nps }, breakdown: breakdown,
         snapshot_range: msi_snapshot_range)
  end

  def evolucion_row(asesor, mes, entries)
    values = entries.to_h { |r| [r.metric, r.value] }
    row = EVOLUCION_METRICS.to_h do |key, metric|
      value = values[metric]
      [key, EVOLUCION_COUNT_KEYS.include?(key) ? value&.to_i : value&.to_f&.round(1)]
    end
    row.merge(asesor: asesor, mes: mes)
  end

  # "Mes creación" llega como etiqueta de Salesforce en d/m/Y (ej.
  # "1/11/2026"); ordenar por el string pondría "1/11/2026" antes de
  # "1/2/2027". Si algún día llega con otro formato se ordena al final en
  # vez de reventar el informe entero.
  def mes_sort_key(mes)
    Date.strptime(mes.to_s, '%d/%m/%Y').to_time.to_i
  rescue ArgumentError, TypeError
    0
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


  def advisor_display_names
    @advisor_display_names ||= (
      account.mazda_orders.where.not(advisor_name_normalized: nil).pluck(:advisor_name_normalized, :advisor_name) +
      account.mazda_opportunities.where.not(advisor_name_normalized: nil).pluck(:advisor_name_normalized, :advisor_name) +
      account.mazda_invoices.where.not(advisor_name_normalized: nil).pluck(:advisor_name_normalized, :advisor_name)
    ).to_h
  end
end
