class AddLanesColumnsToGameDuels < ActiveRecord::Migration[8.1]
  def change
    add_column :game_duels, :revealed_turns, :integer, limit: 2, null: false, default: 0
    add_column :game_duels, :turn_days, :integer, limit: 2
    add_column :game_duels, :challenger_cards_out, :integer, limit: 2, null: false, default: 0
    add_column :game_duels, :opponent_cards_out, :integer, limit: 2, null: false, default: 0
  end
end
