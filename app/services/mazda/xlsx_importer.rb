require 'roo'

# Base class for the Mazda pedidos/completitud Salesforce export importers.
# Subclasses define REQUIRED_COLUMNS, the Salesforce id column, and how to
# map a row's headers/values into model attributes (see SPEC.md).
class Mazda::XlsxImporter
  def initialize(batch)
    @batch = batch
    @account = batch.account
  end

  def call
    headers = sheet.row(1).map { |h| h.to_s.strip }
    validate_required_columns!(headers)
    header_index = headers.each_with_index.to_h

    inserted = 0
    updated = 0
    skipped = 0

    (2..sheet.last_row).each do |r|
      values = sheet.row(r)
      next if values.compact.blank?

      attrs = build_attributes(header_index, values)
      next if attrs[:salesforce_id].blank?

      attrs[:raw_payload] = headers.zip(values.map { |v| v.is_a?(Date) || v.is_a?(Time) || v.is_a?(DateTime) ? v.to_s : v }).to_h

      case upsert_row(attrs)
      when :inserted then inserted += 1
      when :updated then updated += 1
      else skipped += 1
      end
    end

    { row_count: sheet.last_row - 1, rows_inserted: inserted, rows_updated: updated, rows_skipped: skipped }
  end

  private

  attr_reader :batch, :account

  def sheet
    @sheet ||= begin
      tmp = Tempfile.new(['mazda_import', File.extname(batch.original_filename).presence || '.xlsx'], binmode: true)
      tmp.write(batch.source_file.download)
      tmp.rewind
      xlsx = Roo::Spreadsheet.open(tmp.path)
      xlsx.default_sheet = xlsx.sheets.first
      xlsx
    end
  end

  def validate_required_columns!(headers)
    missing = self.class::REQUIRED_COLUMNS - headers
    return if missing.empty?

    raise CustomExceptions::Mazda::MissingColumnsError.new(
      original_filename: batch.original_filename,
      missing_columns: missing,
      hint: missing_columns_hint(missing)
    )
  end

  def missing_columns_hint(_missing)
    nil
  end

  def upsert_row(attrs)
    record = model_scope.find_or_initialize_by(salesforce_id: attrs[:salesforce_id])
    record.import_batch = batch
    was_new_record = record.new_record?
    record.assign_attributes(attrs)
    return :skipped if !was_new_record && !record.changed?

    record.save!
    was_new_record ? :inserted : :updated
  end

  def derive_city(branch)
    return nil if branch.blank?

    branch[/\(([^)]+)\)/, 1] || branch
  end

  def parse_date(value)
    return nil if value.blank?
    return value.to_date if value.respond_to?(:to_date)

    Date.parse(value.to_s)
  rescue ArgumentError
    nil
  end

  def parse_decimal(value)
    return nil if value.blank?
    return value.to_d if value.is_a?(Numeric)

    value.to_s.gsub(/[^\d.,-]/, '').tr(',', '.').to_d
  rescue ArgumentError
    nil
  end

  def parse_int(value)
    decimal = parse_decimal(value)
    decimal&.to_i
  end

  def cell(values, header_index, column_name)
    index = header_index[column_name]
    return nil if index.nil?

    value = values[index]
    value.is_a?(String) ? value.strip.presence : value
  end
end
