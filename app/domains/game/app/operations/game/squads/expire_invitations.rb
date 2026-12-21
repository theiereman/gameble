module Game
  module Squads
    class ExpireInvitations < ApplicationOperation
      def call(now: Time.current)
        SquadInvitation.pending.where(expires_at: ...now).update_all(status: "expired", updated_at: now)
      end
    end
  end
end
