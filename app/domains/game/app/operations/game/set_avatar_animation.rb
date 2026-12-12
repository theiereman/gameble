module Game
  class SetAvatarAnimation < Operation
    def call(player:, animated:)
      player = step require_player(player)

      transaction do
        step lock_bank(player)
        step supporter(player) if animated
        next player if AnimatedAvatar.call(player) == animated

        PlayerState.where(player_id: player.id).update_all(avatar_animated: animated, updated_at: Time.current)
        step publish(AvatarAnimationSet.new(data: { player_id: player.id, animated: }), stream_name: stream_name(player.id))
        player
      end
    end

    private

    def supporter(player)
      SupporterStatus.perks?(player) ? Success() : Failure(:supporter_required)
    end
  end
end
