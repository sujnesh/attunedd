class CreateWhoopConnections < ActiveRecord::Migration[8.1]
  def change
    create_table :whoop_connections do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.string :whoop_user_id
      t.string :scopes
      t.text :access_token_ciphertext
      t.text :refresh_token_ciphertext
      t.datetime :access_token_expires_at
      t.integer :status, default: 0, null: false
      t.datetime :last_synced_at

      t.timestamps
    end
  end
end
