class CustomExceptions::Mazda::MissingColumnsError < CustomExceptions::Base
  def message
    columns = @data[:missing_columns].map { |c| "\"#{c}\"" }.join(', ')
    noun = @data[:missing_columns].size == 1 ? 'la columna' : 'las columnas'
    base = "No se pudo cargar \"#{@data[:original_filename]}\": al archivo le falta #{noun} #{columns}."
    hint = @data[:hint]
    hint.present? ? "#{base}\n\n#{hint}" : base
  end
end
