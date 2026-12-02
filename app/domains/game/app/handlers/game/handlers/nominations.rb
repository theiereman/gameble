module Game
  module Handlers
    module Nominations
      def self.call(event)
        now = event.metadata[:timestamp] || Time.current
        season_number = event.data.fetch(:season_number)
        FeedEntry.record_nomination(season_number:, now:)
        notices = event.data.fetch(:dethroned).map { |player_id| { player_id:, season_number:, created_at: now, updated_at: now } }
        SeatNotice.insert_all!(notices, record_timestamps: false) if notices.any?
      end
    end
  end
end
