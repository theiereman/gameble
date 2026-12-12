class SwapGameDuelsScoresCheck < ActiveRecord::Migration[8.1]
  def up
    validate_check_constraint :game_duels, name: "game_duels_lanes_check"
    validate_check_constraint :game_duels, name: "game_duels_started_lanes_check"
    validate_check_constraint :game_duels, name: "game_duels_scores_by_version_check"
    remove_check_constraint :game_duels, name: "game_duels_scores_check"
  end

  def down
    add_check_constraint :game_duels,
      "challenger_score >= 0 AND challenger_score <= 10 AND opponent_score >= 0 AND opponent_score <= 10 AND (challenger_score + opponent_score) <= 10",
      name: "game_duels_scores_check"
  end
end
