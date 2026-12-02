class CreateMazdaTables < ActiveRecord::Migration[7.1]
  def change
    create_table :mazda_import_batches do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.references :uploaded_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :file_type, null: false
      t.string :original_filename, null: false
      t.datetime :uploaded_at, null: false
      t.integer :row_count, null: false, default: 0
      t.integer :rows_inserted, null: false, default: 0
      t.integer :rows_updated, null: false, default: 0
      t.integer :rows_skipped, null: false, default: 0
      t.string :status, null: false, default: 'processing'
      t.text :error_detail

      t.timestamps
    end
    add_index :mazda_import_batches, [:account_id, :file_type]

    create_table :mazda_orders do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.references :import_batch, foreign_key: { to_table: :mazda_import_batches, on_delete: :nullify }
      t.string :salesforce_id, null: false
      t.string :opportunity_salesforce_id
      t.string :dealer
      t.string :branch
      t.string :city
      t.string :advisor_name
      t.string :advisor_name_normalized
      t.string :order_number
      t.string :account_name
      t.date :order_date
      t.string :status
      t.string :line
      t.string :version_code
      t.string :product_name
      t.string :option
      t.integer :model_year
      t.string :color
      t.decimal :list_price, precision: 14, scale: 2
      t.decimal :unit_price, precision: 14, scale: 2
      t.decimal :discount_pct, precision: 7, scale: 3
      t.decimal :total_price, precision: 14, scale: 2
      t.string :credit_approved
      t.string :bank
      t.string :trade_in
      t.date :delivery_date
      t.datetime :closing_date
      t.string :commercial_actions
      t.string :campaign_origin
      t.string :soat_insurer
      t.string :policy_insurer
      t.string :delivery_duration
      t.jsonb :raw_payload, null: false, default: {}

      t.timestamps
    end
    add_index :mazda_orders, [:account_id, :salesforce_id], unique: true
    add_index :mazda_orders, :opportunity_salesforce_id
    add_index :mazda_orders, :advisor_name_normalized
    add_index :mazda_orders, :city
    add_index :mazda_orders, :order_date

    create_table :mazda_opportunities do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.references :import_batch, foreign_key: { to_table: :mazda_import_batches, on_delete: :nullify }
      t.string :salesforce_id, null: false
      t.string :account_name
      t.string :opportunity_name
      t.string :product_line
      t.string :opportunity_type
      t.string :stage
      t.string :source
      t.date :close_date
      t.date :account_created_at
      t.integer :account_completeness_pct
      t.decimal :opportunity_completeness_pct, precision: 7, scale: 3
      t.string :temperature
      t.string :dealer_code
      t.string :branch
      t.string :city
      t.date :created_at_sf
      t.string :advisor_name
      t.string :advisor_name_normalized
      t.string :quoting_other_brand
      t.string :vehicle_use
      t.string :who_uses_vehicle
      t.string :marital_status
      t.string :occupation
      t.string :monthly_income
      t.jsonb :raw_payload, null: false, default: {}

      t.timestamps
    end
    add_index :mazda_opportunities, [:account_id, :salesforce_id], unique: true
    add_index :mazda_opportunities, :advisor_name_normalized
    add_index :mazda_opportunities, :city

    create_table :mazda_data_quality_flags do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.references :import_batch, foreign_key: { to_table: :mazda_import_batches, on_delete: :nullify }
      t.references :reviewed_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :flag_type, null: false
      t.string :severity, null: false, default: 'warning'
      t.string :subject
      t.text :description
      t.string :source_table
      t.string :source_id
      t.string :status, null: false, default: 'pending'
      t.text :resolution_note
      t.datetime :reviewed_at
      t.datetime :detected_at, null: false

      t.timestamps
    end
    add_index :mazda_data_quality_flags, [:account_id, :status]
    add_index :mazda_data_quality_flags, [:flag_type, :subject]
  end
end
