module Game
  module TradesWaiting
    def self.call(player, now: Time.current)
      return 0 unless player

      relation(player, now:).or(duels_offered(player, now:)).count
    end

    def self.relation(player, now: Time.current)
      Trade.in_progress
        .where(recipient_id: player.id)
        .where(Trade.arel_table[:expires_at].gt(now))
        .where(proposer_id: Accounts::PlayerDirectory.call.in_good_standing.select(:id))
        .where.not(id: proposed_duels)
    end

    def self.duels_offered(player, now: Time.current)
      Trade.in_progress
        .where(proposer_id: player.id, id: proposed_duels)
        .where(Trade.arel_table[:expires_at].gt(now))
        .where(recipient_id: Accounts::PlayerDirectory.call.in_good_standing.select(:id))
    end

    def self.proposed_duels = Duel.where(state: "challenged").where.not(trade_id: nil).select(:trade_id)
    private_class_method :proposed_duels
  end
end
