class SwapGameDuelsChecksForSeasonDuels < ActiveRecord::Migration[8.1]
  SWAPS = {
    "game_duels_lanes_v3_check" => "game_duels_lanes_check",
    "game_duels_started_lanes_v3_check" => "game_duels_started_lanes_check",
    "game_duels_scores_by_rules_check" => "game_duels_scores_by_version_check"
  }.freeze

  def up
    %w[seen_turn clock_restarted_turn].each { validate_check_constraint :game_duel_seats, name: "game_duel_seats_#{it}_check" }
    (SWAPS.keys + %w[game_duels_season_check game_duels_started_season_check]).each { validate_check_constraint :game_duels, name: it }
    SWAPS.each_value { remove_check_constraint :game_duels, name: it }
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
