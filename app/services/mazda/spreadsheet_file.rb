require 'roo'
require 'roo-xls'

# Abre un .xlsx/.xls real o un reporte de Salesforce exportado como tabla
# HTML con extensión .xls/.xlsx (no es un binario real, se detecta por
# contenido). Lo usan tanto el importador (ya con el archivo adjunto a un
# batch) como el controller de carga (para adivinar el tipo de archivo
# antes de guardarlo).
class Mazda::SpreadsheetFile
  def self.open(filename:, content:)
    html_export?(content) ? Mazda::HtmlTableSheet.new(content) : open_with_roo(filename, content)
  end

  def self.html_export?(content)
    /<html|<table/i.match?(content.byteslice(0, 2000).to_s) || false
  end
  private_class_method :html_export?

  def self.open_with_roo(filename, content)
    tmp = Tempfile.new(['mazda_import', File.extname(filename).presence || '.xlsx'], binmode: true)
    tmp.write(content)
    tmp.rewind
    xlsx = Roo::Spreadsheet.open(tmp.path)
    xlsx.default_sheet = xlsx.sheets.first
    xlsx
  end
  private_class_method :open_with_roo
end
