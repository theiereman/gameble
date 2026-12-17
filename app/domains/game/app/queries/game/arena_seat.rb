module Game
  module ArenaSeat
    def self.call(duel, seat, locale:) = ArenaSeatView.for(duel, seat, locale:)
  end
end
