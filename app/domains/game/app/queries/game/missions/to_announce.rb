module Game
  module Missions
    module ToAnnounce
      def self.call(player, finished)
        return [] if finished.empty?

        named = finished.map { |mission, period_start| [ mission, Date.iso8601(period_start) ] }
        uncollected = MissionCompletion.of_period(player.id, named.map(&:last).uniq).where(pack_id: nil).pluck(:mission, :period_start)
        (named & uncollected).map { |mission, _| [ mission, Catalogue.fetch(mission).target ] }
      end
    end
  end
end
