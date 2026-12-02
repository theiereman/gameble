module Game
  class ChooseTitleDisplay < Operation
    def call(player:, display:)
      player = step require_player(player)
      display = step allowed(player, display)

      transaction do
        step lock_bank(player)
        store(player, display)
        step publish(ProfileTitleChosen.new(data: { player_id: player.id, display: }), stream_name: stream_name(player.id))
        WornTitle.call(player)
      end
    end

    private

    def allowed(player, display)
      return Failure(:unknown_title) unless PlayerState::TITLE_DISPLAYS.include?(display)
      return Failure(:not_staff) if display == "staff" && !player.staff?

      Success(display)
    end

    def store(player, display)
      PlayerState.insert({ player_id: player.id }, unique_by: :player_id)
      PlayerState.where(player_id: player.id).update_all(title_display: display, updated_at: Time.current)
    end
  end
end
