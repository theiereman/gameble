module Game
  class DraftSeasonAnnouncementJob < ActiveJob::Base
    queue_as :default

    def perform(season_id)
      season = Catalog::SeasonFacts.call.find(season_id)
      cards = Catalog::CardSeasonFacts.call.where(season_id:).size
      facts = { event: "season_published", season_number: season.number, cards: }
      Accounts::DraftExceptionalCommunication.new.call(facts:)
    end
  end
end
