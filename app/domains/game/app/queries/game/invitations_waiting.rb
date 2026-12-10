module Game
  module InvitationsWaiting
    def self.call(player)
      return 0 unless player

      relation(player).count
    end

    def self.relation(player)
      Invitation.pending
        .where(recipient_id: player.id)
        .where(sender_id: Accounts::PlayerDirectory.call.in_good_standing.select(:id))
    end
  end
end
