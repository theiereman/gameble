module Game
  module Handlers
    module SeasonPublished
      def self.call(event)
        Goal.drop_unpublished(event.data.fetch(:season_id))
        AwardSeatsJob.perform_later(event.data.fetch(:season_id))
        HealBanksJob.perform_later
        DraftSeasonAnnouncementJob.perform_later(event.data.fetch(:season_id))
      end
    end
  end
end
