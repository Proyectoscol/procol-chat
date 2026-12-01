class CreateCalendarioWaitlistNotes < ActiveRecord::Migration[7.1]
  def change
    create_table :calendario_waitlist_notes do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.string :body, null: false

      t.timestamps
    end
  end
end
