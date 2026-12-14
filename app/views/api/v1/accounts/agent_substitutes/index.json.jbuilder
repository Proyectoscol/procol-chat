json.array! @agent_substitutes do |substitute|
  json.partial! 'api/v1/models/agent_substitute', formats: [:json], resource: substitute
end
