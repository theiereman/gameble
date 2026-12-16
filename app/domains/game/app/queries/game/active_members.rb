module Game
  # The players who claimed a daily bonus in the thirty days up to a time, banned, deleted and bot accounts excluded.
  module ActiveMembers
    def self.as_of(time) = DailyBonusClaim.of_active_members(time).distinct.select(:player_id)
  end
end
