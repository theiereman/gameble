module Game
  class ArenaRating < ApplicationRecord
    self.table_name = "game_arena_ratings"

    STARTING = 1200

    def games = wins + losses + draws
  end
end
