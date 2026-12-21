class CreateGameMarketTieReviews < ActiveRecord::Migration[8.1]
  def change
    create_table :game_market_tie_reviews do |t|
      t.references :low_account, null: false, index: false, foreign_key: { to_table: :accounts_players }
      t.references :high_account, null: false, foreign_key: { to_table: :accounts_players }
      t.references :reviewer, null: false, foreign_key: { to_table: :accounts_players }
      t.string :decision, null: false
      t.datetime :reviewed_at, null: false
      t.index [ :low_account_id, :high_account_id ], unique: true, name: "index_game_market_tie_reviews_uniqueness"
      t.check_constraint "low_account_id < high_account_id", name: "game_market_tie_reviews_order_check"
      t.check_constraint "decision = 'linked' OR decision = 'unlinked'", name: "game_market_tie_reviews_decision_check"
    end
  end
end
