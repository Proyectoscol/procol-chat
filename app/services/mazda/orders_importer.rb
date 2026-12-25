class Mazda::OrdersImporter < Mazda::XlsxImporter
  REQUIRED_COLUMNS = [
    'Id 18 dígitos pedido',
    'Nombre del asesor comercial',
    'Fecha inicial del pedido',
    'Oportunidad: Id 18 dígitos'
  ].freeze

  private

  def model_scope
    account.mazda_orders
  end

  def build_attributes(header_index, values)
    branch = cell(values, header_index, 'Sucursal')
    advisor_name = cell(values, header_index, 'Nombre del asesor comercial')

    {
      salesforce_id: cell(values, header_index, 'Id 18 dígitos pedido'),
      opportunity_salesforce_id: cell(values, header_index, 'Oportunidad: Id 18 dígitos'),
      dealer: cell(values, header_index, 'Concesionario'),
      branch: branch,
      city: derive_city(branch),
      advisor_name: advisor_name,
      order_number: cell(values, header_index, 'Número de pedido'),
      account_name: cell(values, header_index, 'Nombre de la cuenta'),
      order_date: parse_date(cell(values, header_index, 'Fecha inicial del pedido')),
      status: cell(values, header_index, 'Estado'),
      line: cell(values, header_index, 'Línea'),
      version_code: cell(values, header_index, 'Versión'),
      product_name: cell(values, header_index, 'Nombre producto pedido'),
      option: cell(values, header_index, 'Opción'),
      model_year: parse_int(cell(values, header_index, 'Año/Modelo')),
      color: cell(values, header_index, 'Color'),
      list_price: parse_decimal(cell(values, header_index, 'Precio Lista')),
      unit_price: parse_decimal(cell(values, header_index, 'Precio Unitario')),
      discount_pct: parse_decimal(cell(values, header_index, 'Porcentaje de descuento')),
      total_price: parse_decimal(cell(values, header_index, 'Precio Total')),
      credit_approved: cell(values, header_index, 'Crédito aprobado'),
      bank: cell(values, header_index, 'Banco'),
      trade_in: cell(values, header_index, 'Retoma'),
      delivery_date: parse_date(cell(values, header_index, 'Fecha de entrega')),
      closing_date: parse_date(cell(values, header_index, 'Fecha de cierre')),
      commercial_actions: normalize_commercial_action(cell(values, header_index, 'Acciones comerciales')),
      campaign_origin: cell(values, header_index, 'Origen de la campaña'),
      soat_insurer: cell(values, header_index, 'SOAT Aseguradora'),
      policy_insurer: cell(values, header_index, 'Póliza Aseguradora'),
      delivery_duration: cell(values, header_index, 'Duración de la entrega'),
      delivery_video_sent: parse_boolean(cell(values, header_index, 'Enviar confirmación y video entrega')),
      policy_registered: parse_boolean(cell(values, header_index, 'Póliza vehículo registrada')),
      registration_status: cell(values, header_index, 'Estado de matrícula')
    }
  end

  # "Ninguna"/"NINGUNA"/"ninguno" vienen como variantes del mismo valor en el
  # export de Salesforce; sin esto, "Acciones comerciales aplicadas" muestra
  # dos filas separadas para lo que es el mismo "sin acción".
  def normalize_commercial_action(value)
    return nil if value.blank?

    value.strip.upcase.sub(/\ANINGUNA\z/, 'NINGUNO')
  end
end
