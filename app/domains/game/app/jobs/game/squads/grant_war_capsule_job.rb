module Game
  module Squads
    class GrantWarCapsuleJob < ActiveJob::Base
      queue_as :default

      class Refused < StandardError; end

      retry_on ActiveRecord::Deadlocked, wait: 5.seconds, attempts: 5
      retry_on Refused, wait: :polynomially_longer, attempts: 6

      def perform(war_token, player_id)
        war = SquadWar.find_by(token: war_token)
        player = Accounts::PlayerById.call(player_id)
        return unless war&.settled? && player

        result = GrantWarCapsule.new.call(player:, war:)
        raise Refused, result.failure.to_s if result.failure?
      end
    end
  end
end
