class ValidateGameDuelPlacementsSeasonChecks < ActiveRecord::Migration[8.1]
  def change
    %w[turn position card_index lane].each do |check|
      validate_check_constraint :game_duel_placements, name: "game_duel_placements_#{check}_check"
    end
  end
end
