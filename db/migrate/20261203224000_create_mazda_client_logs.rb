class CreateMazdaClientLogs < ActiveRecord::Migration[7.1]
  def change
    create_table :mazda_client_logs do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.string :source
      t.text :content, null: false

      t.timestamps
    end
    add_index :mazda_client_logs, [:account_id, :created_at]
  end
end
