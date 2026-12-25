class AddReportFilterScopeToAccountUsers < ActiveRecord::Migration[7.2]
  # Filtros que un agente tiene fijados y no puede quitar en el informe Mazda
  # Completitud, por ejemplo {"city": ["Manizales"]} para el gerente de esa
  # sede. Vacío significa sin restricción (el gerente general).
  #
  # jsonb y no tabla aparte porque el scope se lee entero en cada petición y
  # se escribe entero desde la pantalla de administración; nunca se consulta
  # "qué usuarios tienen Manizales". Mismo sitio que restricted_inbox_ids,
  # que ya restringe por fila en esta tabla.
  #
  # La forma es {clave_de_filtro => [valores]} para que añadir línea o
  # versión mañana no requiera migración: el código itera las claves.
  def change
    add_column :account_users, :report_filter_scope, :jsonb, default: {}, null: false
  end
end
