module Accounts
  class RenewPresence < ApplicationOperation
    def call(token:, at: Time.current)
      Presence.where(token:).update_all(expires_at: at + Presence::LEASE, updated_at: at)
    end
  end
end
