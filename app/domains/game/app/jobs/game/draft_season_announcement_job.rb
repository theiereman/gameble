module Game
  class DraftSeasonAnnouncementJob < ActiveJob::Base
    QUIET_FAILURES = [ *Accounts::AnnouncementSpendGuard::REFUSALS, :announcement_already_drafted ].freeze

    queue_as :default

    def perform(season_id)
      season = Catalog::SeasonFacts.call.find(season_id)
      cards = Catalog::CardSeasonFacts.call.where(season_id:).size
      facts = { event: "season_published", season_number: season.number, cards: }
      event = Accounts::AnnouncementEvents.event("season_published", season.number)

      result = Accounts::DraftExceptionalCommunication.new.call(facts:, event:)
      Rails.logger.info("No announcement drafted for #{event}: #{result.failure}") if stopped_quietly?(result)
    end

    private

    def stopped_quietly?(result)
      result.failure? && QUIET_FAILURES.include?(result.failure)
    end
  end
end
