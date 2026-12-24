module Game
  class HideCustomSet < Operation
    include CustomSetSteps

    def call(player:, token:)
      player = step require_player(player)

      transaction do
        step lock_bank(player)
        custom_set = step locked_custom_set(player, token)
        custom_set.update!(shared_at: nil)
        step published(CustomSetHidden, player, custom_set)
        custom_set
      end
    end
  end
end
