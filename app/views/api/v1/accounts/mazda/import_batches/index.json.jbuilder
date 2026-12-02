json.array! @import_batches do |batch|
  json.partial! 'api/v1/models/mazda_import_batch', formats: [:json], resource: batch
end
