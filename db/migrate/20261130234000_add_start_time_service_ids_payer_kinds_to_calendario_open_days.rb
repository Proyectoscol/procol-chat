class AddStartTimeServiceIdsPayerKindsToCalendarioOpenDays < ActiveRecord::Migration[7.1]
  def change
    add_column :calendario_open_days, :start_time, :time
    add_column :calendario_open_days, :service_ids, :bigint, array: true, default: [], null: false
    add_column :calendario_open_days, :payer_kinds, :string, array: true, default: [], null: false

    add_index :calendario_open_days, :service_ids, using: :gin
  end
end
