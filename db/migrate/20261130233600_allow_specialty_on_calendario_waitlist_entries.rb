# Pedido explicito del usuario (2026-11-30): poder guardar una entrada de
# lista de espera por ESPECIALIDAD ("me da igual el doctor, cualquiera de
# Ginecologia") en vez de obligar a elegir un profesional puntual -- selector
# unico que alterna entre ambos (nunca los dos a la vez, ver validacion
# exactly_one_of_professional_or_specialty en el modelo). professional_id
# pasa a ser opcional (nullable); specialty_id es la alternativa.
class AllowSpecialtyOnCalendarioWaitlistEntries < ActiveRecord::Migration[7.1]
  def change
    change_column_null :calendario_waitlist_entries, :professional_id, true

    add_reference :calendario_waitlist_entries, :specialty, foreign_key: { to_table: :calendario_specialties, on_delete: :cascade }

    add_index :calendario_waitlist_entries, [:specialty_id, :status],
              name: 'index_calendario_waitlist_entries_on_specialty_status'
  end
end
