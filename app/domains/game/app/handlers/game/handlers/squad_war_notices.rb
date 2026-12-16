module Game
  module Handlers
    # Every player on a freshly frozen roster hears of the pairing in the bell.
    module SquadWarNotices
      EVENTS = [ Game::SquadWarStarted ].freeze

      def self.call(event)
        war = SquadWar.find_by!(token: event.data.fetch(:war_token))
        SquadWarMember.where(side_id: war.sides.select(:id)).pluck(:player_id).each { SquadNotice.write(it, "war_started", war.token) }
      end
    end
  end
end
