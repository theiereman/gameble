module Game
  # What one seat reads back of a finished version-2 duel.
  module ShootingSeatView
    def self.call(duel, seat, locale:) = DuelView.for(duel, seat, locale:)
  end
end
