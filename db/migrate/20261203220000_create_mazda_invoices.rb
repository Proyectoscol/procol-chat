class CreateMazdaInvoices < ActiveRecord::Migration[7.1]
  def change
    create_table :mazda_invoices do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.references :import_batch, foreign_key: { to_table: :mazda_import_batches, on_delete: :nullify }
      t.string :salesforce_id, null: false
      t.string :invoice_reference
      t.string :dealer
      t.string :branch
      t.string :billed_to_name
      t.string :billed_to_document_type
      t.string :billed_to_document
      t.string :asset_name
      t.string :vin
      t.string :engine
      t.string :version_code
      t.string :manufacture_vis
      t.string :option
      t.integer :model_year
      t.string :color
      t.date :purchase_date_mcol
      t.decimal :turn_over, precision: 14, scale: 2
      t.string :offer_reference
      t.decimal :subtotal, precision: 14, scale: 2
      t.decimal :total_invoiced, precision: 14, scale: 2
      t.string :replaces_invoice_name
      t.integer :public_sale_count, null: false
      t.string :order_identifier
      t.string :advisor_name
      t.string :advisor_name_normalized
      t.string :agreement_name
      t.string :line
      t.datetime :purchase_date
      t.jsonb :raw_payload, null: false, default: {}

      t.timestamps
    end
    add_index :mazda_invoices, [:account_id, :salesforce_id], unique: true
    add_index :mazda_invoices, :advisor_name_normalized
    add_index :mazda_invoices, :order_identifier
    add_index :mazda_invoices, :purchase_date
  end
end
