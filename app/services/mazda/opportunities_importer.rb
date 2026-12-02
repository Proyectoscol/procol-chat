class Mazda::OpportunitiesImporter < Mazda::XlsxImporter
  REQUIRED_COLUMNS = [
    'ID Oportunidad (18)',
    '% Completitud Oportunidad',
    'Asesor comercial: Nombre completo',
    'Sucursal: Nombre de la cuenta'
  ].freeze

  private

  def model_scope
    account.mazda_opportunities
  end

  # Ya pasó una vez (ver SPEC.md): se subió un export de 38 columnas sin
  # asesor pensando que era el correcto. Si justo esa columna falta,
  # avisamos que probablemente es el export viejo.
  def missing_columns_hint(missing)
    return nil unless missing.include?('Asesor comercial: Nombre completo')

    'Este archivo parece ser un export antiguo del reporte de completitud (sin asesor). ' \
      'Vuelve a Salesforce y descarga el reporte "5. Completitud OPP" actualizado, ' \
      'que debe incluir la columna de asesor comercial, y cárgalo de nuevo.'
  end

  def build_attributes(header_index, values)
    branch = cell(values, header_index, 'Sucursal: Nombre de la cuenta')

    {
      salesforce_id: cell(values, header_index, 'ID Oportunidad (18)'),
      account_name: cell(values, header_index, 'Nombre de la cuenta: Nombre de la cuenta'),
      opportunity_name: cell(values, header_index, 'Nombre de la oportunidad'),
      product_line: cell(values, header_index, 'Línea producto 1'),
      opportunity_type: cell(values, header_index, 'Tipo de oportunidad'),
      stage: cell(values, header_index, 'Etapa'),
      source: cell(values, header_index, 'Origen de oportunidad'),
      close_date: parse_date(cell(values, header_index, 'Fecha de cierre')),
      account_created_at: parse_date(cell(values, header_index, 'Nombre de la cuenta: Fecha de creación')),
      account_completeness_pct: parse_int(cell(values, header_index, '% Completitud Cuenta')),
      opportunity_completeness_pct: parse_decimal(cell(values, header_index, '% Completitud Oportunidad')),
      temperature: cell(values, header_index, 'Temperatura'),
      dealer_code: cell(values, header_index, 'Código concesionario (MCOL)'),
      branch: branch,
      city: derive_city(branch),
      created_at_sf: parse_date(cell(values, header_index, 'Fecha de creación')),
      advisor_name: cell(values, header_index, 'Asesor comercial: Nombre completo'),
      quoting_other_brand: cell(values, header_index, '¿Está cotizando otra marca?'),
      vehicle_use: cell(values, header_index, 'Uso principal de vehículo'),
      who_uses_vehicle: cell(values, header_index, '¿Quién usará el vehículo?'),
      marital_status: cell(values, header_index, 'Estado civil'),
      occupation: cell(values, header_index, 'Ocupación'),
      monthly_income: cell(values, header_index, 'Ingresos mensuales')
    }
  end
end
