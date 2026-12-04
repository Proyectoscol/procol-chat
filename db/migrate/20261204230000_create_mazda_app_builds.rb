class CreateMazdaAppBuilds < ActiveRecord::Migration[7.1]
  def change
    create_table :mazda_app_builds do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.string :platform, null: false
      t.string :version, null: false
      t.references :uploaded_by, foreign_key: { to_table: :users, on_delete: :nullify }

      t.timestamps
    end
    add_index :mazda_app_builds, [:account_id, :platform, :created_at]
  end
end
