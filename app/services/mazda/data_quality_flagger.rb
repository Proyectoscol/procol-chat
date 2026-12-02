# Runs after every Mazda import batch (see SPEC.md, "Casos atípicos").
# Reglas actuales: advisor_sin_oportunidades, ciudad_distinta. Nuevas reglas
# futuras solo agregan un flag_type nuevo, no una tabla nueva.
class Mazda::DataQualityFlagger
  def initialize(account, batch)
    @account = account
    @batch = batch
  end

  def call
    flag_advisors_without_opportunities
    flag_city_mismatches
  end

  private

  attr_reader :account, :batch

  def flag_advisors_without_opportunities
    advisors_with_orders = account.mazda_orders.where.not(advisor_name_normalized: nil).distinct.pluck(:advisor_name_normalized, :advisor_name).to_h
    advisors_with_opportunities = account.mazda_opportunities.where.not(advisor_name_normalized: nil).distinct.pluck(:advisor_name_normalized).to_set

    advisors_with_orders.each do |normalized, display_name|
      next if advisors_with_opportunities.include?(normalized)

      order_count = account.mazda_orders.where(advisor_name_normalized: normalized).count
      upsert_flag(
        flag_type: 'advisor_sin_oportunidades',
        subject: display_name,
        description: "#{order_count} pedido(s) sin ninguna oportunidad asociada por nombre en completitud.",
        source_table: 'mazda_orders',
        source_id: nil
      )
    end
  end

  def flag_city_mismatches
    home_city_by_advisor = compute_home_cities

    account.mazda_orders.where.not(advisor_name_normalized: nil).where.not(city: nil).find_each do |order|
      home_city = home_city_by_advisor[order.advisor_name_normalized]
      next if home_city.blank? || home_city == order.city

      upsert_flag(
        flag_type: 'ciudad_distinta',
        subject: order.advisor_name,
        description: "Pedido #{order.salesforce_id} en \"#{order.city}\", ciudad habitual del asesor es \"#{home_city}\" (#{order.order_date}).",
        source_table: 'mazda_orders',
        source_id: order.salesforce_id
      )
    end
  end

  def compute_home_cities
    counts = account.mazda_orders.where.not(advisor_name_normalized: nil).where.not(city: nil)
                    .group(:advisor_name_normalized, :city).count
    home_city = {}
    counts.each do |(advisor, city), count|
      current = home_city[advisor]
      home_city[advisor] = [city, count] if current.nil? || count > current.last
    end
    home_city.transform_values(&:first)
  end

  def upsert_flag(flag_type:, subject:, description:, source_table:, source_id:)
    flag = account.mazda_data_quality_flags.find_or_initialize_by(flag_type: flag_type, subject: subject, source_id: source_id)
    was_new_record = flag.new_record?

    flag.description = description
    flag.source_table = source_table
    flag.import_batch = batch
    flag.detected_at = was_new_record ? Time.current : flag.detected_at

    if was_new_record
      known_resolution = MazdaDataQualityFlag.known_resolution_for(flag_type, subject)
      flag.status = known_resolution ? 'dismissed' : 'pending'
      flag.resolution_note = known_resolution
      flag.severity = known_resolution ? 'info' : 'warning'
    end

    flag.save!
  end
end
