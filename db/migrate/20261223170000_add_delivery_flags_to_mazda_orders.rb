class AddDeliveryFlagsToMazdaOrders < ActiveRecord::Migration[7.2]
  # Dos banderas que ya venían en el export de Salesforce pero se quedaban
  # enterradas en raw_payload, donde no se pueden filtrar ni indexar:
  #
  #   "Enviar confirmación y video entrega" -> delivery_video_sent
  #   "Póliza vehículo registrada"          -> policy_registered
  #
  # Las necesitan las tarjetas de "Entregas" (con/sin video) y "Seguros en
  # entregas" del dashboard. Para seguros no sirve policy_insurer: su valor
  # vacío es el literal "-" de Salesforce (1377 de 1698 pedidos), no NULL, y
  # no distingue "no se registró póliza" de "no se conoce".
  def up
    # Deliberadamente de tres estados: nil significa "Salesforce no trajo el
    # campo", distinto de false ("marcado que no"). Con NOT NULL + default
    # false, un pedido sin dato se contaría como incumplimiento.
    # rubocop:disable Rails/ThreeStateBooleanColumn
    add_column :mazda_orders, :delivery_video_sent, :boolean
    add_column :mazda_orders, :policy_registered, :boolean
    # rubocop:enable Rails/ThreeStateBooleanColumn

    add_index :mazda_orders, [:account_id, :delivery_video_sent]
    add_index :mazda_orders, [:account_id, :policy_registered]

    # Los pedidos ya importados conservan el payload crudo, así que no hace
    # falta volver a cargar los Excel para llenar las dos columnas.
    execute(<<~SQL.squish)
      UPDATE mazda_orders SET
        delivery_video_sent = CASE raw_payload->>'Enviar confirmación y video entrega'
                                WHEN 'verdadero' THEN true WHEN 'falso' THEN false END,
        policy_registered   = CASE raw_payload->>'Póliza vehículo registrada'
                                WHEN 'verdadero' THEN true WHEN 'falso' THEN false END
      WHERE raw_payload IS NOT NULL
    SQL
  end

  def down
    remove_column :mazda_orders, :delivery_video_sent
    remove_column :mazda_orders, :policy_registered
  end
end
