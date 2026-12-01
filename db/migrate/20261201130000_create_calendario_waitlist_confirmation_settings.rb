class CreateCalendarioWaitlistConfirmationSettings < ActiveRecord::Migration[7.1]
  def change
    create_table :calendario_waitlist_confirmation_settings do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.references :inbox, null: false, foreign_key: { on_delete: :cascade }
      t.string :content_sid
      t.string :friendly_name
      t.jsonb :variable_mapping, default: {}, null: false
      t.boolean :active, default: true, null: false
      # Mismo criterio que Calendario::AppointmentEventTrigger#test_mode:
      # default TRUE a proposito -- nunca sale un mensaje real hasta que un
      # admin lo desactive a mano, despues de revisar notas privadas de
      # prueba. Ver Calendario::WaitlistConfirmationRunner.
      t.boolean :test_mode, default: true, null: false

      t.timestamps
    end

    # Un solo registro por cuenta -- a diferencia de los disparadores de
    # citas (varios, uno por combinacion de evento/servicio/pagador), esta
    # es una sola confirmacion global al ingresar a la lista de espera.
    add_index :calendario_waitlist_confirmation_settings, :account_id, unique: true,
                                                                       name: 'idx_waitlist_confirmation_settings_on_account'
  end
end
