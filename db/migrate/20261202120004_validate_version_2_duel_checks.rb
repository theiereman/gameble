class ValidateVersion2DuelChecks < ActiveRecord::Migration[8.1]
  def change
    %w[game_duels_mode_check game_duels_version_1_check game_duels_version_2_check game_duels_started_v1_check game_duels_started_v2_check].each do |name|
      validate_check_constraint :game_duels, name:
    end
    validate_check_constraint :game_duel_seats, name: "game_duel_seats_mode_check"
  end
end
