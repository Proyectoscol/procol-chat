class Mazda::LeadsImporter < Mazda::XlsxImporter
  REQUIRED_COLUMNS = [
    'Interacción digital: Nombre de la interacción digital',
    'Interacción digital: Nombre del propietario'
  ].freeze

  private

  def model_scope
    account.mazda_leads
  end

  def build_attributes(header_index, values)
    {
      salesforce_id: cell(values, header_index, 'Interacción digital: Nombre de la interacción digital'),
      created_at_sf: parse_datetime(cell(values, header_index, 'Fecha de creación (hora)')),
      branch: cell(values, header_index, 'Sucursal del concesionario'),
      account_name: cell(values, header_index, 'Cuenta'),
      source: cell(values, header_index, 'Fuente del registro'),
      origin: cell(values, header_index, 'Origen'),
      sub_origin: cell(values, header_index, 'Sub origen'),
      models_of_interest: cell(values, header_index, 'Modelos de interés'),
      temperature: cell(values, header_index, 'Temperatura'),
      status: cell(values, header_index, 'Estado'),
      last_followup_at: parse_datetime(cell(values, header_index, 'Fecha último seguimiento')),
      brand_relationship: cell(values, header_index, 'Relación con la marca'),
      has_vehicle: cell(values, header_index, '¿Tiene vehículo actualmente?'),
      who_uses_vehicle: cell(values, header_index, '¿Quién usará el vehículo?'),
      loss_reason: cell(values, header_index, 'Motivo de pérdida'),
      dealer: cell(values, header_index, 'Concesionario'),
      authorizes_data_use: cell(values, header_index, '¿Autoriza el uso de datos?'),
      campaign: cell(values, header_index, 'Campaña'),
      time_to_first_contact_min: parse_decimal(cell(values, header_index, 'Tiempo primer contacto (min)')),
      effective_sale: (parse_decimal(cell(values, header_index, 'Venta Efectiva')) || 0).positive?,
      won_leads_count: parse_int(cell(values, header_index, 'Conteo Leads Ganados')),
      proactive_contact_campaign: cell(values, header_index, 'Campaña contacto proactivo'),
      managed_directly_by_dealer: cell(values, header_index, 'Gestionado directo por concesionario'),
      model_fill_pct: parse_decimal(cell(values, header_index, '% Llenado modelo leads')),
      advisor_name: cell(values, header_index, 'Interacción digital: Nombre del propietario'),
      creation_month: parse_date(cell(values, header_index, 'Mes creación')),
      dealer_time_management: cell(values, header_index, '¿Calcular gestión tiempo concesionario?')
    }
  end

  # Time.zone.strptime (NO DateTime.strptime): ver invoices_importer.rb
  # para el bug real que esto evita (corrimiento de 5 horas al releer en
  # America/Bogota).
  def parse_datetime(value)
    return nil if value.blank?
    return value if value.is_a?(Time) || value.is_a?(DateTime)

    Time.zone.strptime(value, '%d/%m/%Y %I:%M %p')
  rescue ArgumentError
    parse_date(value)&.in_time_zone(Time.zone)
  end
end
