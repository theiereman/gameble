module Game
  class AcceptChallenge < Operation
    include DuelChallenging
    include TradeSteps

    def call(player:, token:, move_number:, deck_token: nil)
      player = step require_player(player)
      duel = step seated_duel(player, token)

      transaction do
        duel, seats = lock_duel(duel)
        step answerable(duel, seats, player, move_number)
        step(duel.current_rules? ? Success() : Failure(:superseded))
        challenger = Accounts::PlayerDirectory.call.find_by(id: seats[:challenger].player_id)
        step eligible_opponent(player, challenger)
        step war_stake_connected(duel, player, challenger)
        deck = step FrozenDeck.for(player, deck_token:)
        step stake_trade(duel, seats, player) if duel.trade_id
        start(duel, seats, deck:)
        step duel_published(DuelChallengeAccepted, player, duel, seats)
        duel
      end
    end

    private

    def war_stake_connected(duel, player, challenger)
      return Success() unless duel.squad_war_id && DuelStake.exists?(duel_id: duel.id)

      DuelEligibility.stake_allowed?(player, challenger) ? Success() : Failure(:stake_unavailable)
    end

    def stake_trade(duel, seats, player)
      return Failure(:stake_unavailable) if MarketPort.tied_accounts(player).include?(seats[:challenger].player_id)

      trade = Trade.find(duel.trade_id)
      now = Time.current
      return Failure(:trade_changed) unless trade.open? && trade.revision == duel.trade_revision && !trade.expired?(now)

      DuelStake.where(duel_id: duel.id, side: "opponent").update_all(reserved_at: now, updated_at: now)
      trade.update!(status: "duelled")
      Success()
    end
  end
end
