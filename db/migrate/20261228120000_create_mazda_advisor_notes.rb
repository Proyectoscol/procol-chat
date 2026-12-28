class CreateMazdaAdvisorNotes < ActiveRecord::Migration[7.2]
  # Notas de seguimiento sobre un asesor: congelan las cifras que se veían al
  # escribirlas, llevan una fecha de revisión y se encadenan para que el
  # historial cuente la conversación completa y no una lista de recordatorios
  # sueltos.
  def change
    create_table :mazda_advisor_notes do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.bigint :author_id, null: false
      t.bigint :parent_note_id

      # La misma clave normalizada que usa todo el informe, más el nombre tal
      # cual se veía: si Salesforce cambia la escritura (ya pasó con
      # LOIZA/LOAIZA), la nota histórica no debe quedar huérfana ni ilegible.
      t.string :advisor_name_normalized, null: false
      t.string :advisor_name, null: false

      # Ciudad en la que se escribió. Se guarda aquí y no se deduce después
      # para poder filtrar por el scope del lector sin cruzar con pedidos.
      t.string :city

      t.text :body, null: false

      # Filtros con los que se creó. Guardan la FORMA de la ventana (el
      # preset) y no solo las fechas, para poder resolver el periodo
      # equivalente al revisar: "mes anterior" en enero es diciembre.
      t.jsonb :filters, null: false, default: {}

      # Valores de las tarjetas congelados. Se guardan junto a los filtros y
      # no se recalculan después: si alguien reimporta los Excel, el "antes"
      # cambiaría bajo los pies y la comparación dejaría de significar nada.
      t.jsonb :snapshot, null: false, default: {}

      t.date :review_on, null: false
      t.string :status, null: false, default: 'pending'
      t.string :outcome
      t.datetime :reviewed_at

      t.timestamps
    end

    add_index :mazda_advisor_notes, [:account_id, :advisor_name_normalized],
              name: 'idx_mazda_notes_on_account_and_advisor'
    # Para el contador de vencidas del sidebar.
    add_index :mazda_advisor_notes, [:account_id, :status, :review_on],
              name: 'idx_mazda_notes_on_account_status_review'
    add_index :mazda_advisor_notes, :parent_note_id
  end
end
