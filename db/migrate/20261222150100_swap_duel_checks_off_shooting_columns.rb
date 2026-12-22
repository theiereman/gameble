class SwapDuelChecksOffShootingColumns < ActiveRecord::Migration[8.1]
  def up
    validate_check_constraint :game_duels, name: "game_duels_version_1_ending_check"
    validate_check_constraint :game_duels, name: "game_duels_version_2_row_check"
    remove_check_constraint :game_duels, name: "game_duels_version_1_check"
    remove_check_constraint :game_duels, name: "game_duels_version_2_shape_check"
  end

  def down
    add_check_constraint :game_duels, "NOT rules_version = 1 OR challenger_life IS NULL AND opponent_life IS NULL AND shooter IS NULL AND " \
      "ending IS NULL AND shot_days IS NULL", name: "game_duels_version_1_check", validate: false
    add_check_constraint :game_duels, "NOT rules_version = 2 OR state::text <> 'refused'::text AND (ending IS NOT NULL) = (state::text = 'finished'::text) AND " \
      "(state::text <> 'active'::text AND state::text <> 'finished'::text OR challenger_life IS NOT NULL AND opponent_life IS NOT NULL) AND " \
      "(state::text <> 'active'::text OR shooter IS NOT NULL) AND (ending IS NULL OR ending::text = 'ko'::text OR ending::text = 'own_riposte_ko'::text OR " \
      "ending::text = 'life'::text OR ending::text = 'absence'::text OR ending::text = 'removed'::text) AND " \
      "(shooter IS NULL OR shooter::text = 'challenger'::text OR shooter::text = 'opponent'::text) AND " \
      "(mode::text = 'deferred'::text) = (shot_days IS NOT NULL) AND (shot_days IS NULL OR shot_days >= 1 AND shot_days <= 3) AND " \
      "forfeited_by IS NULL", name: "game_duels_version_2_shape_check", validate: false
  end
end
