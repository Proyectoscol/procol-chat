class Mazda::InvoicesImporter < Mazda::XlsxImporter
  REQUIRED_COLUMNS = [
    'Nombre de la factura',
    'Venta público',
    'Fecha de compra',
    'Activo: Línea Texto'
  ].freeze

  private

  def model_scope
    account.mazda_invoices
  end

  def build_attributes(header_index, values)
    advisor_name = cell(values, header_index, 'Nombre Asesor Comercial Pedido')

    {
      salesforce_id: cell(values, header_index, 'Nombre de la factura'),
      invoice_reference: cell(values, header_index, 'Número de factura'),
      dealer: cell(values, header_index, 'Facturado por: Nombre de la cuenta'),
      branch: cell(values, header_index, 'Activo: Sucursal: Nombre de la cuenta'),
      billed_to_name: cell(values, header_index, 'Facturado a: Nombre de la cuenta'),
      billed_to_document_type: cell(values, header_index, 'Tipo de documento (Facturado a)'),
      billed_to_document: cell(values, header_index, 'Documento (Facturado a)'),
      asset_name: cell(values, header_index, 'Activo: Nombre de activo'),
      vin: cell(values, header_index, 'Activo: Serie o VIN'),
      engine: cell(values, header_index, 'Activo: Motor'),
      version_code: cell(values, header_index, 'Activo: Versión'),
      manufacture_vis: cell(values, header_index, 'Activo: Fabricación o VIS'),
      option: cell(values, header_index, 'Activo: Opción'),
      model_year: parse_int(cell(values, header_index, 'Activo: Año/Modelo')),
      color: cell(values, header_index, 'Activo: Color'),
      purchase_date_mcol: parse_date(cell(values, header_index, 'Activo: Fecha de compra a MCOL')),
      turn_over: parse_decimal(cell(values, header_index, 'Turn over')),
      offer_reference: cell(values, header_index, 'Número de pedido'),
      subtotal: parse_decimal(cell(values, header_index, 'Subtotal')),
      total_invoiced: parse_decimal(cell(values, header_index, 'Total facturado')),
      replaces_invoice_name: cell(values, header_index, 'Factura que reemplaza: Nombre de la factura'),
      public_sale_count: parse_int(cell(values, header_index, 'Venta público')),
      order_identifier: cell(values, header_index, 'Activo: Asignado a pedido: Identificador del pedido'),
      advisor_name: advisor_name,
      agreement_name: cell(values, header_index, 'Activo: Asignado a pedido: Oportunidad: Convenio: Nombre del convenio'),
      line: cell(values, header_index, 'Activo: Línea Texto'),
      purchase_date: parse_datetime(cell(values, header_index, 'Fecha de compra'))
    }
  end

  # "Fecha de compra" trae hora ("27/11/2026 12:03 PM"), a diferencia de
  # Pedidos/Oportunidades que solo traen fecha — es la fecha real de
  # facturación, la que debe reemplazar el proxy closing_date del pedido.
  #
  # Time.zone.strptime (NO DateTime.strptime): DateTime.strptime interpreta
  # la hora como UTC al no traer offset explícito en el string de
  # Salesforce — al guardarla en una columna datetime y releerla en la
  # zona horaria de la cuenta (America/Bogota, UTC-5), cada factura se
  # corría 5 horas hacia atrás y caía en el día anterior (ej. "1/11/2026"
  # terminaba guardado como "31/10/2026 19:00"). Esto rompía cualquier
  # filtro por mes/día exacto de purchase_date — detectado porque el
  # dashboard no mostraba ninguna factura filtrando "solo noviembre"
  # aunque sí había facturas reales ese mes.
  def parse_datetime(value)
    return nil if value.blank?
    return value if value.is_a?(Time) || value.is_a?(DateTime)

    Time.zone.strptime(value, '%d/%m/%Y %I:%M %p')
  rescue ArgumentError
    parse_date(value)&.in_time_zone(Time.zone)
  end
end
