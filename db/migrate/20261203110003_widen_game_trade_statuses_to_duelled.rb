# PostgreSQL stores `column IN (...)` on a varchar column in a form that db/schema.rb does not round-trip.
class WidenGameTradeStatusesToDuelled < ActiveRecord::Migration[8.1]
  def up
    remove_check_constraint :game_trades, name: "game_trades_status_check"
    add_check_constraint :game_trades, "(status::text = 'open'::text OR status::text = 'cancelled'::text OR status::text = 'declined'::text OR status::text = 'accepted'::text OR status::text = 'expired'::text OR status::text = 'duelled'::text)",
      name: "game_trades_status_check", validate: false
  end

  def down
    remove_check_constraint :game_trades, name: "game_trades_status_check"
    add_check_constraint :game_trades, "(status::text = 'open'::text OR status::text = 'cancelled'::text OR status::text = 'declined'::text OR status::text = 'accepted'::text OR status::text = 'expired'::text)", name: "game_trades_status_check"
  end
end
