module Accounts
  class PurgePresences < ApplicationOperation
    def call(now: Time.current, limit: 1000)
      ids = Presence.where(expires_at: ..now).limit(limit).pluck(:id)
      Presence.where(id: ids).delete_all
    end
  end
end
