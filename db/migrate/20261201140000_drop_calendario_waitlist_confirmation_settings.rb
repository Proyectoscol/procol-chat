# Reemplazado por un trigger_kind nuevo (on_waitlist_entry_create) dentro
# de Calendario::AppointmentEventTrigger -- pedido explicito del usuario:
# "esto quitalo... y creala aca [Notificaciones] como nuevo item". La tabla
# ya se habia desplegado a produccion sin ninguna fila real todavia (el
# unico uso fue local, nunca se llego a configurar desde la UI real), asi
# que no hace falta migrar datos, solo revertir limpio.
class DropCalendarioWaitlistConfirmationSettings < ActiveRecord::Migration[7.1]
  def change
    drop_table :calendario_waitlist_confirmation_settings do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.references :inbox, null: false, foreign_key: { on_delete: :cascade }
      t.string :content_sid
      t.string :friendly_name
      t.jsonb :variable_mapping, default: {}, null: false
      t.boolean :active, default: true, null: false
      t.boolean :test_mode, default: true, null: false

      t.timestamps
    end
  end
end
