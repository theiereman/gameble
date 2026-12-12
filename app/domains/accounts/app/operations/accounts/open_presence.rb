module Accounts
  class OpenPresence < ApplicationOperation
    def call(player_id:, token:, at: Time.current)
      Presence.create!(player_id:, token:, expires_at: at + Presence::LEASE)
    end
  end
end
