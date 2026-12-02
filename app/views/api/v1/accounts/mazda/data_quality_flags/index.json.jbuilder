json.array! @flags do |flag|
  json.partial! 'api/v1/models/mazda_data_quality_flag', formats: [:json], resource: flag
end
