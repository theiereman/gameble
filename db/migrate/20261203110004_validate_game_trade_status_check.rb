class ValidateGameTradeStatusCheck < ActiveRecord::Migration[8.1]
  def change
    validate_check_constraint :game_trades, name: "game_trades_status_check"
  end
end
