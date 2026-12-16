module Game
  class DraftSeasonAnnouncementJob < ActiveJob::Base
    queue_as :default

    def perform(season_id)
      season = Catalog::SeasonFacts.call.find(season_id)
      cards = Catalog::CardSeasonFacts.call.where(season_id:).size
      facts = { event: "season_published", season_number: season.number, cards: }
      event = Accounts::AnnouncementEvents.event("season_published", season.number)

      result = Accounts::DraftExceptionalCommunication.new.call(facts:, event:)
      Rails.logger.info("No announcement drafted for #{event}: #{result.failure}") if stopped_by_guard?(result)
    end

    private

    def stopped_by_guard?(result)
      result.failure? && Accounts::AnnouncementSpendGuard::REFUSALS.include?(result.failure)
    end
  end
end
