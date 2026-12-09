module Game
  class EndChallengesOf < Operation
    include DuelSteps

    def call(player:, partner: nil)
      player = step require_account(player)

      transaction do
        duels = challenges(player, partner)
        TradeLocks.players(player.id, *DuelSeat.where(duel_id: duels.map(&:id)).where.not(player_id: nil).pluck(:player_id))
        duels.each { |duel| step end_one(player, duel) }
        player
      end
    end

    class Silent < EndChallengesOf
      include Game::Silent
    end

    private

    def challenges(player, partner)
      ids = DuelSeat.where(player_id: player.id, status: %w[invited seated]).select(:duel_id)
      duels = Duel.where(id: ids, state: DuelClock::CHALLENGE_STATES)
      duels = duels.where(id: DuelSeat.where(player_id: partner.id).select(:duel_id)) if partner
      duels.order(:id).to_a
    end

    def end_one(player, duel)
      duel, seats = lock_duel(duel)
      return Success() unless DuelClock::CHALLENGE_STATES.include?(duel.state)

      lapse(player, duel, seats)
    end
  end
end
