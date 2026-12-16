module Game
  module Squads
    class GrantWarCapsuleJob < ActiveJob::Base
      queue_as :default

      retry_on ActiveRecord::Deadlocked, wait: 5.seconds, attempts: 5

      def perform(war_token, player_id)
        war = SquadWar.find_by(token: war_token)
        player = Accounts::PlayerById.call(player_id)
        return unless war&.settled? && player

        GrantWarCapsule.new.call(player:, war:).value!
      end
    end
  end
end
