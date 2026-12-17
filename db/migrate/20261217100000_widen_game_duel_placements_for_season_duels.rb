# The season duel lasts until a side leads by 100 and places up to five cards a turn from a deck of fifteen into five slots,
# kept in the lane column.
class WidenGameDuelPlacementsForSeasonDuels < ActiveRecord::Migration[8.1]
  def change
    remove_check_constraint :game_duel_placements, "turn >= 1 AND turn <= 4", name: "game_duel_placements_turn_check"
    add_check_constraint :game_duel_placements, "turn >= 1 AND turn <= 200", name: "game_duel_placements_turn_check", validate: false

    remove_check_constraint :game_duel_placements, "position >= 1 AND position <= 3", name: "game_duel_placements_position_check"
    add_check_constraint :game_duel_placements, "position >= 1 AND position <= 5", name: "game_duel_placements_position_check", validate: false

    remove_check_constraint :game_duel_placements, "card_index IS NULL OR card_index >= 0 AND card_index <= 11",
      name: "game_duel_placements_card_index_check"
    add_check_constraint :game_duel_placements, "card_index IS NULL OR card_index >= 0 AND card_index <= 14",
      name: "game_duel_placements_card_index_check", validate: false

    remove_check_constraint :game_duel_placements, "lane IS NULL OR lane >= 1 AND lane <= 3", name: "game_duel_placements_lane_check"
    add_check_constraint :game_duel_placements, "lane IS NULL OR lane >= 1 AND lane <= 5", name: "game_duel_placements_lane_check", validate: false
  end
end
