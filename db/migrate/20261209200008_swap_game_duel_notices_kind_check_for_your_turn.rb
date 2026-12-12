class SwapGameDuelNoticesKindCheckForYourTurn < ActiveRecord::Migration[8.1]
  def up
    validate_check_constraint :game_duel_notices, name: "game_duel_notices_kind_v3_check"
    remove_check_constraint :game_duel_notices, name: "game_duel_notices_kind_v2_check"
  end

  def down
    add_check_constraint :game_duel_notices, "kind ~ '^(received|your_shot|reminder|to_launch|lapsed|finished)$'", name: "game_duel_notices_kind_v2_check"
  end
end
