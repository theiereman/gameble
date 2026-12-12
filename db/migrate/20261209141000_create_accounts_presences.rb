class CreateAccountsPresences < ActiveRecord::Migration[8.1]
  def change
    create_table :accounts_presences do |t|
      t.references :player, null: false, foreign_key: { to_table: :accounts_players }, index: false
      t.string :token, null: false
      t.datetime :expires_at, null: false
      t.timestamps

      t.index :token, unique: true
      t.index [ :player_id, :expires_at ]
      t.index :expires_at
    end
  end
end
