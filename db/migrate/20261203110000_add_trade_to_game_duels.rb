class AddTradeToGameDuels < ActiveRecord::Migration[8.1]
  def change
    add_reference :game_duels, :trade, index: false, foreign_key: { to_table: :game_trades, validate: false }
    add_column :game_duels, :trade_revision, :string
  end
end
