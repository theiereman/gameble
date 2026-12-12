module Accounts
  class ReadClerkBanReason < ApplicationOperation
    def call(session_token:)
      claims = step ClerkClient.new.verify_session(session_token)
      player_ids = Identity.where(clerk_user_id: claims.fetch("sub")).select(:player_id)
      CurrentBanReason.for_player(Player.where.not(banned_at: nil).find_by(id: player_ids))
    end
  end
end
