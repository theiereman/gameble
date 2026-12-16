module Game
  module Squads
    class CreateSquad < Operation
      include SquadSteps

      def call(player:, name:, visibility: "public")
        player = step require_player(player)
        name = name.is_a?(String) ? name.strip : name
        step valid_name(name)
        step valid_visibility(visibility)

        transaction do
          player = step lock_open_player(player)
          state = lock_state(player)
          step free_of_squad(player)
          step cooled_down(state)
          squad = step found(player, name, visibility)
          seat(squad, player)
          mark_changed(state)
          step publish(SquadCreated.new(data: { squad_token: squad.token, name_key: squad.name_key, player_ids: [ player.id ] }), stream_name: stream_name(player.id))
          squad
        end
      end

      private

      def valid_name(name) = NameKey.valid?(name) ? Success() : Failure(:invalid_squad_name)

      def valid_visibility(visibility) = VISIBILITIES.include?(visibility) ? Success() : Failure(:invalid_squad_visibility)

      def found(player, name, visibility)
        key = NameKey.of(name)
        return Failure(:squad_name_taken) if Squad.live.exists?(name_key: key)

        Success(Squad.transaction(requires_new: true) do
          Squad.create!(name:, name_key: key, visibility:, leader_id: player.id, name_review_at: Time.current, **Crest.columns)
        end)
      rescue ActiveRecord::RecordNotUnique
        Failure(:squad_name_taken)
      end
    end
  end
end
