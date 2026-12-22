module Game
  class FollowCustomSet < Operation
    def call(player:, token:)
      player = step require_player(player)

      transaction do
        step lock_bank(player)
        custom_set = step shown_by_another(player, token)
        next custom_set if CustomSetFollow.exists?(player_id: player.id, custom_set_id: custom_set.id)

        step room_left(player)
        CustomSetFollow.create!(player_id: player.id, custom_set_id: custom_set.id)
        data = { player_id: player.id, author_id: custom_set.player_id, custom_set_id: custom_set.id }
        step publish(CustomSetFollowed.new(data:), stream_name: stream_name(player.id))
        custom_set
      end
    end

    private

    def shown_by_another(player, token)
      custom_set = SharedCustomSets.visible_to(player).where.not(player_id: player.id).find_by(token:) if token.is_a?(String)
      custom_set ? Success(custom_set) : Failure(:custom_set_not_found)
    end

    def room_left(player)
      FollowedCustomSets.of(player).count < CustomSetFollow::LIMIT ? Success() : Failure(:too_many_followed_sets)
    end
  end
end
