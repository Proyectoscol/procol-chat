class AddRegistrationStatusToMazdaOrders < ActiveRecord::Migration[7.2]
  # "Estado de matrícula" ya venía en el export de Salesforce pero se quedaba
  # en raw_payload, donde no se puede filtrar ni indexar. Lo necesita la
  # tarjeta de Matrículas, que es el indicador que abre el panel de
  # referencia de Autoland y que nosotros no teníamos.
  #
  # Valores reales: "Matriculado", "Solicitado" y "-" (el vacío de
  # Salesforce, que se guarda como nil).
  def up
    add_column :mazda_orders, :registration_status, :string
    add_index :mazda_orders, [:account_id, :registration_status]

    execute(<<~SQL.squish)
      UPDATE mazda_orders
      SET registration_status = NULLIF(raw_payload->>'Estado de matrícula', '-')
      WHERE raw_payload IS NOT NULL
    SQL
  end

  def down
    remove_column :mazda_orders, :registration_status
  end
end
