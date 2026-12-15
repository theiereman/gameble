module Game
  module OwnMetrics
    module Rank
      def self.for(player, service, grade, now:)
        return if (grade || 0) < Services::SEATED_GRADE

        standings = SeatAssignment.call(SeatRace.call(from: Catalog::PublishedSeason.call&.published_at, to: now)).fetch(service)
        position = standings.index { it.player_id == player.id }
        position + 1 if position
      end
    end
  end
end
