class CreateMobileEventsAndAddSyncVersionToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :sync_version, :integer, default: 0, null: false

    create_table :mobile_events do |t|
      t.references :user, null: false, foreign_key: true
      t.string :event_id, null: false
      t.string :device_id
      t.string :event_type, null: false
      t.jsonb :payload
      t.jsonb :response_snapshot
      t.integer :sync_version
      t.datetime :processed_at

      t.timestamps
    end

    add_index :mobile_events, [:user_id, :event_id], unique: true
  end
end
