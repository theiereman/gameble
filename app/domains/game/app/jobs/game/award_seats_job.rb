module Game
  class AwardSeatsJob < ActiveJob::Base
    queue_as :default

    retry_on ActiveRecord::Deadlocked, ActiveRecord::LockWaitTimeout, wait: :polynomially_longer, attempts: 5

    def perform(season_id)
      result = AwardSeats.new.call(season: Catalog::SeasonFacts.call.find(season_id))
      result.value! unless result.failure? && result.failure == :already_awarded
    end
  end
end
