module Game
  module ChallengeSeatView
    def self.call(duel, seat, locale:) = ChallengeView.for(duel, seat, locale:)
  end
end
