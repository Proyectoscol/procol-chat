class Mazda::ProcessImportBatchJob < ApplicationJob
  queue_as :low

  def perform(batch)
    importer = importer_for(batch).new(batch)
    stats = importer.call

    batch.update!(stats.merge(status: 'done'))
    Mazda::DataQualityFlagger.new(batch.account, batch).call
  rescue CustomExceptions::Mazda::MissingColumnsError => e
    batch.update!(status: 'failed', error_detail: e.message)
  rescue StandardError => e
    batch.update!(status: 'failed', error_detail: e.message)
    raise
  end

  private

  def importer_for(batch)
    case batch.file_type
    when 'pedidos' then Mazda::OrdersImporter
    when 'completitud' then Mazda::OpportunitiesImporter
    when 'facturas' then Mazda::InvoicesImporter
    when 'leads' then Mazda::LeadsImporter
    else
      raise ArgumentError, "unknown mazda import file_type: #{batch.file_type}"
    end
  end
end
