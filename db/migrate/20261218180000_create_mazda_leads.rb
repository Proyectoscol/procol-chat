class CreateMazdaLeads < ActiveRecord::Migration[7.1]
  def change
    create_table :mazda_leads do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.references :import_batch, foreign_key: { to_table: :mazda_import_batches, on_delete: :nullify }
      t.string :salesforce_id, null: false
      t.datetime :created_at_sf
      t.string :branch
      t.string :account_name
      t.string :source
      t.string :origin
      t.string :sub_origin
      t.string :models_of_interest
      t.string :temperature
      t.string :status
      t.datetime :last_followup_at
      t.string :brand_relationship
      t.string :has_vehicle
      t.string :who_uses_vehicle
      t.text :loss_reason
      t.string :dealer
      t.string :authorizes_data_use
      t.string :campaign
      t.decimal :time_to_first_contact_min, precision: 10, scale: 2
      t.boolean :effective_sale, null: false, default: false
      t.integer :won_leads_count
      t.string :proactive_contact_campaign
      t.string :managed_directly_by_dealer
      t.decimal :model_fill_pct, precision: 7, scale: 3
      t.string :advisor_name
      t.string :advisor_name_normalized
      t.date :creation_month
      t.string :dealer_time_management
      t.jsonb :raw_payload, null: false, default: {}

      t.timestamps
    end
    add_index :mazda_leads, %i[account_id salesforce_id], unique: true
    add_index :mazda_leads, :advisor_name_normalized
    add_index :mazda_leads, :creation_month
  end
end
