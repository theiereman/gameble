class CreateGameConversations < ActiveRecord::Migration[8.1]
  def change
    create_table :game_conversations do |t|
      t.string :token, null: false, limit: 24
      t.string :kind, null: false, limit: 10
      t.references :trade, foreign_key: { to_table: :game_trades }, index: { unique: true }
      t.timestamps

      t.index :token, unique: true
      t.check_constraint "kind IN ('trade')", name: "game_conversations_kind_check"
      t.check_constraint "kind <> 'trade' OR trade_id IS NOT NULL", name: "game_conversations_trade_check"
    end
  end
end
