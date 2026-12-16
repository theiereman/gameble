module Game
  module Squads
    class SetSquadVisibility < Operation
      include SquadSteps

      def call(player:, visibility:)
        player = step require_player(player)
        step valid_visibility(visibility)

        transaction do
          squad = step led_squad(player)
          squad.update!(visibility:)
          step publish(SquadVisibilityChanged.new(data: { squad_token: squad.token, visibility:, player_ids: member_ids(squad) }), stream_name: stream_name(player.id))
          squad
        end
      end

      private

      def valid_visibility(visibility) = VISIBILITIES.include?(visibility) ? Success() : Failure(:invalid_squad_visibility)
    end
  end
end
