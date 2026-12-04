# Salesforce a veces exporta sus reportes como una tabla HTML guardada con
# extensión .xls (no es un binario XLS real, Roo no puede abrirlo). Esta
# clase expone la misma interfaz mínima que usa Mazda::XlsxImporter
# (#row, #last_row) para que el resto del importador no tenga que saber
# si el archivo es un xlsx/xls real o uno de estos "xls" disfrazados.
class Mazda::HtmlTableSheet
  def initialize(raw_content)
    doc = Nokogiri::HTML(transcode_to_utf8(raw_content))
    table = doc.at_css('table')
    raise ArgumentError, 'no se encontró ninguna tabla en el archivo HTML' if table.nil?

    @rows = table.css('tr').map { |tr| tr.css('th, td').map { |cell| cell.text.strip.presence } }
  end

  def last_row
    @rows.size
  end

  def row(index)
    @rows[index - 1]
  end

  private

  def transcode_to_utf8(raw_content)
    # Forzar binario primero: si el archivo viene en latin1 (como suele
    # exportarlo Salesforce), Ruby ya lo etiqueta "UTF-8" al leerlo y
    # cualquier slice/regex sobre bytes inválidos revienta antes de poder
    # leer el charset real declarado en el <meta> del HTML.
    binary = raw_content.dup.force_encoding('ASCII-8BIT')
    charset = binary[0, 2000][/charset=["']?([\w-]+)/i, 1] || 'UTF-8'
    binary.force_encoding(charset).encode('UTF-8', invalid: :replace, undef: :replace)
  rescue EncodingError, ArgumentError
    binary.force_encoding('UTF-8').scrub
  end
end
