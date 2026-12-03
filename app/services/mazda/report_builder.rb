# Queries derivadas para el reporte Mazda (ver SPEC.md, sección "Tablas/vistas
# derivadas para el dashboard"). No son tablas nuevas: todo se calcula sobre
# mazda_orders / mazda_opportunities ya cargadas.
class Mazda::ReportBuilder
  # advisor filtra por advisor_name_normalized (no advisor_name): pedidos y
  # oportunidades vienen de dos exports de Salesforce distintos y el mismo
  # asesor puede tener mayúsculas/tildes/espacios distintos en cada uno
  # (ver SPEC.md, "Auditoría del cruce pedidos ↔ asesor").
  ORDER_FILTER_COLUMNS = { city: :city, advisor: :advisor_name_normalized, line: :line, product: :product_name }.freeze
  OPPORTUNITY_FILTER_COLUMNS = {
    city: :city, advisor: :advisor_name_normalized, opportunity_type: :opportunity_type,
    origin: :source, stage: :stage, temperature: :temperature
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

  def advisor_ranking
    orders = filtered_orders.where.not(advisor_name: nil)
    total = orders.count.to_f
    counts = orders.group(:advisor_name, :city).count
    by_advisor = counts.group_by { |(advisor, _city), _count| advisor }

    rows = by_advisor.map do |advisor, advisor_rows|
      _, city = advisor_rows.max_by { |(_advisor, _city), count| count }&.first
      order_count = advisor_rows.sum { |_key, count| count }
      top_version = orders.where(advisor_name: advisor).group(:line, :product_name).count.max_by { |_key, count| count }

      {
        advisor: advisor,
        city: city,
        orders_count: order_count,
        pct: pct(order_count, total),
        top_line: top_version&.first&.first,
        top_product_name: top_version&.first&.last
      }
    end
    rows.sort_by { |row| -row[:orders_count] }
  end

  def opportunities_completeness_by(column)
    opportunities = filtered_opportunities.where.not(column => nil)
    opportunities.group(column).pluck(
      column,
      Arel.sql('round(avg(opportunity_completeness_pct)::numeric, 1)'),
      Arel.sql('round(avg(account_completeness_pct)::numeric, 1)'),
      Arel.sql('count(*)')
    ).map { |key, avg_opp, avg_acc, count| { key: key, avg_opportunity_completeness: avg_opp, avg_account_completeness: avg_acc, count: count } }
                 .sort_by { |row| -row[:count] }
  end

  def opportunities_breakdown(column)
    group_count(filtered_opportunities, column)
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

  def advisor_funnel
    opportunities = filtered_opportunities.where.not(advisor_name: nil)
    won_salesforce_ids = account.mazda_orders.where.not(opportunity_salesforce_id: nil).distinct.pluck(:opportunity_salesforce_id).to_set

    rows = opportunities.group(:advisor_name).pluck(
      :advisor_name,
      Arel.sql('array_agg(salesforce_id)'),
      Arel.sql('round(avg(opportunity_completeness_pct)::numeric, 1)')
    ).map do |advisor, ids, avg_completeness|
      total = ids.size
      won = ids.count { |id| won_salesforce_ids.include?(id) }
      { advisor: advisor, opportunities_count: total, won_count: won, closing_rate_pct: pct(won, total.to_f),
        avg_opportunity_completeness: avg_completeness }
    end
    rows.sort_by { |row| -row[:opportunities_count] }
  end

  def anomalies
    account.mazda_data_quality_flags.order(detected_at: :desc)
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
      temperature: distinct_values(account.mazda_opportunities, :temperature)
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

  def filtered_orders(range = date_range)
    relation = account.mazda_orders
    relation = relation.where(order_date: range) if range.present?
    apply_filters(relation, ORDER_FILTER_COLUMNS)
  end

  def filtered_opportunities(range = date_range)
    relation = account.mazda_opportunities
    relation = relation.where(created_at_sf: range) if range.present?
    apply_filters(relation, OPPORTUNITY_FILTER_COLUMNS)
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

  def avg(relation, column)
    value = relation.average(column)
    value&.round(1)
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

  # id = advisor_name_normalized (lo que se filtra en el backend), name = un
  # nombre legible cualquiera de los dos exports para mostrar en el dropdown.
  def advisor_filter_options
    pairs = account.mazda_orders.where.not(advisor_name_normalized: nil).pluck(:advisor_name_normalized, :advisor_name) +
            account.mazda_opportunities.where.not(advisor_name_normalized: nil).pluck(:advisor_name_normalized, :advisor_name)
    pairs.to_h.sort.map { |normalized, display_name| { id: normalized, name: display_name } }
  end
end
