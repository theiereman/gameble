module Game
  class RateSeasonDuelJob < ActiveJob::Base
    queue_as :default

    def perform(duel_id) = RateSeasonDuel.new.call(duel_id:)
  end
end
