module Game
  class AwardSeatsJob < ActiveJob::Base
    queue_as :default

    def perform(season_id)
      result = AwardSeats.new.call(season: Catalog::Season.find(season_id))
      result.value! unless result.failure? && result.failure == :already_awarded
    end
  end
end
