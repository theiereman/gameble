module Accounts
  # The accounts that may act on the staff queue today: the ones `ActingStaff` accepts, as a relation.
  module StaffPlayers
    ROLES = %w[moderator administrator].freeze

    def self.call
      Player.in_good_standing.where(role: ROLES).order(:id)
    end
  end
end
