class Api::V1::Accounts::Mazda::ImportBatchesController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?

  def index
    @import_batches = Current.account.mazda_import_batches.order(created_at: :desc).limit(50)
  end

  def show
    @import_batch = Current.account.mazda_import_batches.find(params[:id])
  end

  # Un solo botón de carga: el tipo de archivo (pedidos/completitud/
  # facturas/leads) se detecta por las columnas que trae, no lo elige el
  # usuario.
  def create
    file = params[:file]
    return render json: { error: 'file is required' }, status: :unprocessable_entity if file.blank?

    file_type, error = detect_file_type(file)
    return render json: { error: error }, status: :unprocessable_entity if file_type.nil?

    batch = Current.account.mazda_import_batches.new(
      file_type: file_type,
      original_filename: file.original_filename,
      uploaded_at: Time.current,
      uploaded_by_id: Current.user&.id
    )
    batch.source_file.attach(file)
    batch.save!

    render json: { id: batch.id, status: batch.status, file_type: batch.file_type }
  end

  private

  def detect_file_type(file)
    content = file.read
    file.rewind
    sheet = Mazda::SpreadsheetFile.open(filename: file.original_filename, content: content)
    headers = sheet.row(1).to_a.map { |h| h.to_s.strip }

    missing = {
      'pedidos' => Mazda::OrdersImporter::REQUIRED_COLUMNS - headers,
      'completitud' => Mazda::OpportunitiesImporter::REQUIRED_COLUMNS - headers,
      'facturas' => Mazda::InvoicesImporter::REQUIRED_COLUMNS - headers,
      'leads' => Mazda::LeadsImporter::REQUIRED_COLUMNS - headers
    }

    detected = missing.find { |_type, columns| columns.empty? }
    return [detected.first, nil] if detected

    [nil, undetected_file_type_message(file.original_filename, missing)]
  rescue StandardError => e
    [nil, "No se pudo leer \"#{file.original_filename}\": #{e.message}"]
  end

  def undetected_file_type_message(filename, missing)
    detail = missing.map { |type, columns| "Como #{type} le falta: #{columns.join(', ')}." }.join(' ')
    tipos = missing.keys.to_sentence(two_words_connector: ' o ', last_word_connector: ' o ', locale: :en)
    "No se pudo determinar si \"#{filename}\" es el reporte de #{tipos}. #{detail}"
  end
end
