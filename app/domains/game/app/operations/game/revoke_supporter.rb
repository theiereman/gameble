module Game
  class RevokeSupporter < Operation
    def self.refusal(staff:, player:)
      return :administrator_required unless Accounts::Relations.players.acting_staff?(staff) && staff.administrator?
      return :player_not_found unless Accounts::Relations.player?(player) && player.persisted? && !player.removed?

      :supporter_not_granted unless SupporterStatus.call(player)
    end

    def call(staff:, player:, now: Time.current)
      step permitted(staff, player)

      transaction do
        player.lock!("FOR NO KEY UPDATE")
        staff = Accounts::Relations.players.lock("FOR SHARE").find_by(id: staff.id)
        step permitted(staff, player)
        PlayerState.where(player_id: player.id).update_all(supporter_at: nil, avatar_animated: false, updated_at: now)
        step publish(SupporterRevoked.new(data: { player_id: player.id, staff_id: staff.id }), stream_name: stream_name(player.id))
        player
      end
    end

    private

    def permitted(staff, player)
      code = self.class.refusal(staff:, player:)
      code ? Failure(code) : Success()
    end
  end
end
