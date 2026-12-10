module Game
  module LanesSeatView
    def self.call(duel, seat, locale:) = DuelView.for(duel, seat, locale:)
  end
end
