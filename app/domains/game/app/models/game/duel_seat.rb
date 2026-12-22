module Game
  class DuelSeat < ApplicationRecord
    self.table_name = "game_duel_seats"
    self.ignored_columns += %w[seum_ready seen_move_number]

    belongs_to :duel, class_name: "Game::Duel", inverse_of: :seats
  end
end
