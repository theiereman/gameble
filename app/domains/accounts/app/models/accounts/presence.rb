module Accounts
  class Presence < ApplicationRecord
    self.table_name = "accounts_presences"

    LEASE = 5.minutes

    belongs_to :player, class_name: "Accounts::Player"

    scope :live, ->(now) { where("expires_at > ?", now) }
  end
end
