module Game
  module LanesSeatView
    TURN_SECONDS = DuelClock::TURN.to_i
    ABSENCE_SECONDS = DuelClock::ABSENCE.to_i

    def self.call(duel, seat, locale:) = LanesDuelView.for(duel, seat, locale:)
  end
end
