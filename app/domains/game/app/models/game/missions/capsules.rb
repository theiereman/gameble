module Game
  module Missions
    module Capsules
      def self.row(player_id, kind, pool:, now:, random:)
        Pack.row(player_id:, kind:, season_id: pool.season_id, available_at: now, card_season_ids: cards(kind, pool:, random:))
      end

      def self.cards(kind, pool:, random:)
        case kind
        when :daily_mission then Draw.pack(odds: DrawOdds::DAILY_MISSION, size: Pack::DAILY_MISSION_SIZE, random:, pool:)
        when :weekly_mission then RewardDraw.cards(odds: DrawOdds::WEEKLY_MISSION, size: Pack::WEEKLY_MISSION_SIZE, random:, pool:)
        end
      end
    end
  end
end
