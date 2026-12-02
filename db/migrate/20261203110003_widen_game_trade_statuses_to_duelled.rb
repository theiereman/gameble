class WidenGameTradeStatusesToDuelled < ActiveRecord::Migration[8.1]
  def up
    remove_check_constraint :game_trades, name: "game_trades_status_check"
    add_check_constraint :game_trades, "status IN ('open', 'cancelled', 'declined', 'accepted', 'expired', 'duelled')",
      name: "game_trades_status_check", validate: false
  end

  def down
    remove_check_constraint :game_trades, name: "game_trades_status_check"
    add_check_constraint :game_trades, "status IN ('open', 'cancelled', 'declined', 'accepted', 'expired')", name: "game_trades_status_check"
  end
end
