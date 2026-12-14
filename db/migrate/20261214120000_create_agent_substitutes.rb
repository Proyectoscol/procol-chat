class CreateAgentSubstitutes < ActiveRecord::Migration[7.1]
  def change
    create_table :agent_substitutes do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.references :substitute_user, null: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.references :created_by, foreign_key: { to_table: :users, on_delete: :nullify }

      t.timestamps
    end

    add_index :agent_substitutes, [:account_id, :user_id], unique: true
  end
end
