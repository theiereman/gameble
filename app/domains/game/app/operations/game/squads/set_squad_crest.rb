module Game
  module Squads
    class SetSquadCrest < Operation
      include SquadSteps

      def call(player:, crest:)
        player = step require_player(player)
        crest = step valid_crest(crest)

        transaction do
          squad = step led_squad(player)
          squad.update!(Crest.columns(crest))
          step publish(SquadCrestSet.new(data: { squad_token: squad.token, **crest, player_ids: member_ids(squad) }), stream_name: stream_name(player.id))
          squad
        end
      end

      private

      def valid_crest(crest)
        choice = Crest::DEFAULT.keys.index_with { crest.to_h[it] }
        Crest.valid?(**choice) ? Success(choice) : Failure(:invalid_squad_crest)
      end
    end
  end
end
