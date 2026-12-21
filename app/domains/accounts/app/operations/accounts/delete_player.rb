module Accounts
  class DeletePlayer < ApplicationOperation
    def call(player:, allow_banned: false)
      player = step require_player(player, allow_banned:)

      transaction do
        # Locked before the delete event: its handlers take the bank lock, so this order cannot deadlock with an opening.
        player.lock!("FOR NO KEY UPDATE")
        step require_player(player, allow_banned:)
        step publish(PlayerDeleted.new(data: { player_id: player.id }), stream_name: "Accounts::Player$#{player.id}")
        DataExport.where(player_id: player.id).delete_all
        AnnouncementDismissal.where(player_id: player.id).delete_all
        ReleaseNoteRead.where(player_id: player.id).delete_all
        PushDevice.where(player_id: player.id).delete_all
        Presence.where(player_id: player.id).delete_all
        Feedback.where(player_id: player.id).delete_all
        clerk_user_ids = Identity.where(player_id: player.id).through_clerk.distinct.pluck(:clerk_user_id)
        Identity.where(player_id: player.id).delete_all
        erase_clerk_users_after_commit(clerk_user_ids - Identity.where(clerk_user_id: clerk_user_ids).pluck(:clerk_user_id))
        player.update!(steam_id: nil, persona_name: nil, last_seen_at: nil, last_exported_at: nil, menu_theme: nil, folded_notes: [], token: Player.generate_unique_secure_token,
          deleted_at: Time.current, stream_key: Player.new_stream_key)
        player
      end
    end

    private

    def erase_clerk_users_after_commit(clerk_user_ids)
      transaction = ApplicationRecord.current_transaction
      clerk_user_ids.each { |id| transaction.after_commit { DeleteClerkUserJob.perform_later(id) } }
    end

    def require_player(player, allow_banned:)
      player.is_a?(Player) && player.persisted? && (allow_banned || !player.banned?) && !player.deleted? ? Success(player) : Failure(:player_required)
    end
  end
end
