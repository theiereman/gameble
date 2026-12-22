module Game
  class ShowCustomSet < Operation
    include CustomSetSteps

    def call(player:, token:)
      player = step require_player(player)

      transaction do
        step lock_bank(player)
        custom_set = step locked_custom_set(player, token)
        step name_allowed(custom_set)
        custom_set.update!(shared_at: Time.current) unless custom_set.shared_at
        step published(CustomSetShown, player, custom_set)
        custom_set
      end
    end

    private

    def name_allowed(custom_set) = custom_set.name_refused? ? Failure(:name_refused) : Success()
  end
end
