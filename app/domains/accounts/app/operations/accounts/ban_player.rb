module Accounts
  class BanPlayer < ApplicationOperation
    def self.refusal(staff:, player:)
      return :staff_required unless ActingStaff.call(staff)
      return :player_not_found unless player.is_a?(Player) && player.persisted? && !player.deleted?
      return :cannot_ban_self if player.id == staff.id
      return :outranked unless staff.outranks?(player)

      :already_banned if player.banned?
    end

    def call(staff:, player:, reason:)
      step permitted(staff, player)
      reason = step cleaned(reason)

      transaction do
        player.lock!("FOR NO KEY UPDATE")
        staff = Player.lock("FOR SHARE").find_by(id: staff.id)
        step permitted(staff, player)
        step publish(PlayerBanned.new(data: { player_id: player.id, staff_id: staff.id }), stream_name: "Accounts::Player$#{player.id}")
        now = Time.current
        Report.unhandled.where(reported: player, subject_kind: %w[profile trade_message]).update_all(handled_at: now, updated_at: now)
        PushDevice.where(player_id: player.id).delete_all
        ModerationAction.create!(kind: :ban, player:, staff:, reason:, created_at: now)
        player.update!(banned_at: now, stream_key: Player.new_stream_key)
        player
      end
    end

    private

    def permitted(staff, player)
      code = self.class.refusal(staff:, player:)
      code ? Failure(code) : Success()
    end

    def cleaned(reason)
      reason = BanReason.clean(reason)
      return Failure(:reason_required) unless reason
      return Failure(:reason_too_long) if reason.length > BanReason::LENGTH

      Success(reason)
    end
  end
end
