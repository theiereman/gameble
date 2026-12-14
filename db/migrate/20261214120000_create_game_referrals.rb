class CreateGameReferrals < ActiveRecord::Migration[8.1]
  def change
    create_table :game_referrals do |t|
      t.references :referrer, null: false, foreign_key: { to_table: :accounts_players }
      t.references :referee, index: { unique: true }, foreign_key: { to_table: :accounts_players }
      t.references :pack, foreign_key: { to_table: :game_packs }
      t.datetime :settled_at
      t.timestamps
    end
  end
end
