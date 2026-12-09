module Accounts
  class NoteReachable < ApplicationOperation
    LEASE = 45.seconds
    UNCHANGED_FOR = 10.seconds

    def call(player_id:, at: Time.current)
      Player.in_good_standing
        .where(id: player_id)
        .where("reachable_until IS NULL OR reachable_until <= ?", at + LEASE - UNCHANGED_FOR)
        .update_all(reachable_until: at + LEASE)
    end
  end
end
