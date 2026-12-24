module Game
  class RecheckSharedGoals < Operation
    def call(player:)
      player = step require_player(player)

      transaction do
        step lock_bank(player)
        out_of_sight(player).delete_all
        DropReachedGoals.call([ player.id ])
        step publish(SharedGoalsRechecked.new(data: { player_id: player.id }), stream_name: stream_name(player.id))
        player
      end
    end

    private

    def out_of_sight(player)
      own = CustomSet.where(player_id: player.id).select(:id)
      Goal.where(player_id: player.id).where.not(custom_set_id: nil).where.not(custom_set_id: own)
        .where.not(custom_set_id: FollowedCustomSets.of(player).select(:id))
    end
  end
end
