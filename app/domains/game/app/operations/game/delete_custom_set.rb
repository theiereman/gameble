module Game
  class DeleteCustomSet < Operation
    include CustomSetSteps

    def call(player:, token:)
      player = step require_player(player)

      transaction do
        step lock_bank(player)
        custom_set = step locked_custom_set(player, token)
        goal_player_ids = SharedGoalHolders.of_set(custom_set.id)
        CustomSet.where(id: custom_set.id).delete_all
        step Accounts::HandleReports.new.call(subject_kind: "custom_set_name", subject_token: custom_set.token)
        step publish(CustomSetDeleted.new(data: { player_id: player.id, custom_set_id: custom_set.id, goal_player_ids: }), stream_name: stream_name(player.id))
        custom_set.name
      end
    end
  end
end
