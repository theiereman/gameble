module Game
  module OwnMetrics
    Post = Data.define(:service, :grade, :seat_held, :season_figure, :race) do
      def self.none = new(nil, 0, false, 0, nil)

      def self.for(player, row, now:, dormant:)
        new(row.service, row.grade || 1, !row.seat_season.nil?, season_figure(player, row.service, now:), Race.for(player, row, now:, dormant:))
      end

      def self.season_figure(player, service, now:)
        from = Catalog::PublishedSeason.call&.published_at
        standing = SeatRace.call(from:, to: now, service:, grade: Services::GRADES.first.grade).fetch(service).find { it.player_id == player.id }
        standing&.figure || 0
      end

      def rank = race&.rank
    end
  end
end
