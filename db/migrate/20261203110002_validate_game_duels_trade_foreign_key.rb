class ValidateGameDuelsTradeForeignKey < ActiveRecord::Migration[8.1]
  def change
    validate_foreign_key :game_duels, :game_trades, column: :trade_id
  end
end
