# Responde "¿ya hay agenda abierta para este profesional en este dia/franja?"
# y, si hace falta, la abre -- mismo criterio de advertencia-no-bloqueo que
# Calendario::AppointmentAvailabilityChecker: la asistente puede confirmar un
# horario sin agenda abierta (olvido del doctor, caso excepcional) y esto
# abre la agenda por ella en vez de obligarla a ir a Agendas primero.
class Calendario::OpenDayCoverage
  # service_id/payer_kind: opcionales -- pedido explicito del usuario para
  # que "crear de todas formas" (sin agenda abierta) deje la apertura
  # auto-creada alineada con el flujo manual de Abrir Agenda: el servicio y
  # la modalidad de ESTA cita puntual quedan habilitados explicitamente, en
  # vez de abrir "para todo" por accidente. La hora de inicio se deja en
  # blanco a proposito (pedido explicito: "no la vamos a tener en cuenta").
  pattr_initialize [:account!, :professional_id!, :starts_at!, { service_id: nil }, { payer_kind: nil }]

  def covered?
    return true if professional_id.blank? || starts_at.blank?

    covering_open_days.exists?
  end

  def ensure!
    return if covered?

    Calendario::OpenDay.create!(
      account: account, professional_id: professional_id, date: date, time_window: window,
      service_ids: service_id.present? ? [service_id] : [], payer_kinds: payer_kind.present? ? [payer_kind] : []
    )
  end

  # Permisivo, no restrictivo -- pedido explicito del usuario para TODA la
  # plataforma: una apertura que YA existe pero fue habilitada solo para
  # otro servicio/otra modalidad no debe bloquear, solo advertir (mismo
  # criterio que open_day_missing). Si hay varias filas cubriendo la misma
  # fecha/franja (ej. una "solo particular" y otra "solo EPS"), basta con
  # que UNA permita el servicio/payer de esta cita -- vacio en una fila
  # sigue significando "aplica a todos" (ver Calendario::OpenDay).
  def service_allowed?
    return true if service_id.blank?

    covering_open_days.any? { |open_day| open_day.service_ids.blank? || open_day.service_ids.include?(service_id) }
  end

  def payer_allowed?
    return true if payer_kind.blank?

    covering_open_days.any? { |open_day| open_day.payer_kinds.blank? || open_day.payer_kinds.include?(payer_kind) }
  end

  def date
    local_starts_at.to_date
  end

  def window
    local_starts_at.hour < 12 ? 'morning' : 'afternoon'
  end

  private

  def covering_open_days
    @covering_open_days ||= Calendario::OpenDay.where(professional_id: professional_id, date: date)
                                               .where(time_window: %w[full_day] + [window])
  end

  def local_starts_at
    zone = ActiveSupport::TimeZone[account&.reporting_timezone.presence || 'UTC']
    starts_at.in_time_zone(zone)
  end
end
