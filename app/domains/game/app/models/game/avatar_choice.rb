module Game
  # One avatar choice of a player, keyed by the event it published.
  class AvatarChoice < ApplicationRecord
    self.table_name = "game_avatar_choices"
  end
end
