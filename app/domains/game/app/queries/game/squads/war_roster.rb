module Game
  module Squads
    module WarRoster
      def self.player_ids(war_token)
        war = SquadWar.find_by(token: war_token)
        return [] unless war

        SquadWarMember.where(side_id: war.sides.select(:id)).distinct.pluck(:player_id)
      end
    end
  end
end
