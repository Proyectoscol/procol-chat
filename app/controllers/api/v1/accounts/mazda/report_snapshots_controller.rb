# Webhook genérico para los informes de Salesforce que son agregados
# pre-calculados (asesor×línea, asesor×etapa, etc.), no filas de detalle
# con salesforce_id propio — a diferencia de import_batches (Pedidos/
# Oportunidades/Facturas). Ver MazdaReportSnapshot para el porqué del
# modelo "evento histórico, nunca sobrescribe".
#
# Payload esperado (JSON):
#   {
#     "report_key": "oportunidades_x_etapa_y_asesor",
#     "run_at": "2026-12-04T08:00:00-05:00",
#     "range_start": "2026-01-01",   # null para informes relativos a hoy
#     "range_end": "2026-12-04",     # null para informes relativos a hoy
#     "rows": [
#       { "dimensions": { "asesor": "Juan Pérez", "etapa": "Cotización" }, "metrics": { "count": 10 } },
#       ...
#     ]
#   }
class Api::V1::Accounts::Mazda::ReportSnapshotsController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?

  def create
    report_key = params[:report_key].to_s
    run_at = parse_run_at(params[:run_at])
    rows = params[:rows]

    return render json: { error: 'report_key is required' }, status: :unprocessable_entity if report_key.blank?
    return render json: { error: 'run_at is invalid or missing' }, status: :unprocessable_entity if run_at.nil?
    return render json: { error: 'rows is required and must be an array' }, status: :unprocessable_entity unless rows.is_a?(Array)

    snapshots = build_snapshots(report_key, run_at, rows)
    return render json: { error: 'no valid metric rows found in payload' }, status: :unprocessable_entity if snapshots.empty?

    MazdaReportSnapshot.insert_all!(snapshots)
    render json: { inserted: snapshots.size }
  end

  private

  def parse_run_at(value)
    return nil if value.blank?

    Time.zone.parse(value.to_s)
  rescue ArgumentError, TypeError
    nil
  end

  # dimensions/metrics tienen claves dinámicas por informe (asesor, línea,
  # etapa, mes...) que no se pueden listar de antemano con `permit` — se
  # convierten a Hash plano explícitamente en vez de usar strong params,
  # ya que este endpoint ya está protegido por api_access_token +
  # check_admin_authorization? (no recibe input de usuarios finales).
  def build_snapshots(report_key, run_at, rows)
    range_start = params[:range_start].presence
    range_end = params[:range_end].presence
    now = Time.current

    rows.map { |row| row.respond_to?(:to_unsafe_h) ? row.to_unsafe_h : row }.flat_map do |row|
      dimensions = (row['dimensions'] || row[:dimensions] || {}).to_h
      metrics = (row['metrics'] || row[:metrics] || {}).to_h
      metrics.filter_map do |metric, value|
        next if value.blank?

        {
          account_id: Current.account.id,
          report_key: report_key,
          run_at: run_at,
          range_start: range_start,
          range_end: range_end,
          dimensions: dimensions,
          metric: metric.to_s,
          value: value,
          created_at: now,
          updated_at: now
        }
      end
    end
  end
end
