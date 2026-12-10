module Accounts
  class ClosePresence < ApplicationOperation
    def call(token:)
      Presence.where(token:).delete_all
    end
  end
end
