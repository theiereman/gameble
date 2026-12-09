module Game
  # One card a seat placed in a turn, or the single row of a seat that had no room and confirmed a placement of no card.
  class DuelPlacement < ApplicationRecord
    self.table_name = "game_duel_placements"

    belongs_to :duel, class_name: "Game::Duel", inverse_of: :placements

    def no_card? = card_index.nil?
  end
end
