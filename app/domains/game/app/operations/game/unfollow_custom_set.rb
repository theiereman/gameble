module Game
  class UnfollowCustomSet < Operation
    def call(player:, token:)
      player = step require_player(player)

      transaction do
        step lock_bank(player)
        follow = CustomSetFollow.joins(:custom_set).find_by(player_id: player.id, game_custom_sets: { token: }) if token.is_a?(String)
        next if follow.nil?

        follow.delete
        Goal.where(player_id: player.id, custom_set_id: follow.custom_set_id).delete_all
        step publish(CustomSetUnfollowed.new(data: { player_id: player.id, custom_set_id: follow.custom_set_id }), stream_name: stream_name(player.id))
        follow
      end
    end
  end
end
