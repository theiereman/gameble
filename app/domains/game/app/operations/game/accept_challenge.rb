module Game
  class AcceptChallenge < Operation
    include DuelChallenging
    include TradeSteps

    def call(player:, token:, move_number:, deck_token: nil, first: engine::ROLES[SecureRandom.random_number(engine::ROLES.size)])
      player = step require_player(player)
      duel = step seated_duel(player, token)

      transaction do
        duel, seats = lock_duel(duel)
        step answerable(duel, seats, player, move_number)
        step(duel.current_rules? ? Success() : Failure(:superseded))
        step befriended(player, Accounts::PlayerDirectory.call.find_by(id: seats[:challenger].player_id))
        deck = step FrozenDeck.for(player, deck_token:)
        step stake_trade(duel, seats, player) if duel.trade_id
        start(duel, seats, first, deck:)
        step duel_published(DuelChallengeAccepted, player, duel, seats)
        duel
      end
    end

    private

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
