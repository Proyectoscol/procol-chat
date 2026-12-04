class CreateMazdaReportSnapshots < ActiveRecord::Migration[7.1]
  def change
    create_table :mazda_report_snapshots do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.references :import_batch, foreign_key: { to_table: :mazda_import_batches, on_delete: :nullify }
      t.string :report_key, null: false
      t.datetime :run_at, null: false
      t.date :range_start
      t.date :range_end
      t.jsonb :dimensions, null: false, default: {}
      t.string :metric, null: false
      t.decimal :value, precision: 14, scale: 3, null: false

      t.timestamps
    end
    add_index :mazda_report_snapshots, [:account_id, :report_key, :run_at]
    add_index :mazda_report_snapshots, :dimensions, using: :gin
  end
end
