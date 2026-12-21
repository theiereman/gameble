module Game
  module Handlers
    # Every player on a roster hears of the pairing and of the result in the bell.
    module SquadWarNotices
      EVENTS = [ Game::SquadWarStarted, Game::SquadWarSettled ].freeze
      KINDS = { Game::SquadWarStarted => "war_started", Game::SquadWarSettled => "war_result" }.freeze

      def self.call(event)
        war = SquadWar.find_by!(token: event.data.fetch(:war_token))
        kind = KINDS.fetch(event.class)
        roster = SquadWarMember.where(side_id: war.sides.select(:id)).pluck(:player_id)
        present = Accounts::PlayerDirectory.call.where(id: roster, deleted_at: nil).pluck(:id)
        present.each { SquadNotice.write(it, kind, war.token) }
      end
    end
  end
end
