module Game
  class AcceptChallenge < Operation
    include DuelChallenging
    include TradeSteps

    def call(player:, token:, move_number:, first: engine::ROLES[SecureRandom.random_number(engine::ROLES.size)])
      player = step require_player(player)
      duel = step seated_duel(player, token)

      transaction do
        duel, seats = lock_duel(duel)
        step answerable(duel, seats, player, move_number)
        deck = step FrozenDeck.for(player)
        staked = DuelStake.exists?(duel_id: duel.id)
        staked ? step(accept_stake(duel, seats, player, deck)) : start(duel, seats, deck, first)
        step duel_published(staked ? DuelStakeAccepted : DuelChallengeAccepted, player, duel, seats)
        lapse_enqueued(duel) if staked
        duel
      end
    end

    private

    def accept_stake(duel, seats, player, deck)
      now = Time.current
      mine = DuelStake.where(duel_id: duel.id, side: "opponent")
      lines = mine.order(:card_season_id).to_h { [ it.card_season_id, it.quantity ] }
      holdings = TradeLocks.holdings(player.id, lines.keys)
      return Failure(:stake_unavailable) if enough_copies(lines, holdings).failure?

      reserve(lines, holdings, now)
      mine.update_all(reserved_at: now, updated_at: now)
      duel.update!(state: "accepted", opponent_cards: snapshot(deck), move_number: next_move(duel), move_deadline_at: duel.deferred? ? duel.move_deadline_at : now + DuelClock::ACCEPT)
      seats[:opponent].update!(deck_token: deck.deck_token)
      Success()
    end

    def start(duel, seats, deck, first)
      lives = lives_for(first)
      duel.update!(state: "active", started_at: Time.current, first_caller: first.to_s, shooter: first.to_s, challenger_life: lives[:challenger],
        opponent_life: lives[:opponent], opponent_cards: snapshot(deck), move_number: next_move(duel), move_deadline_at: duel.mode == "live" ? Time.current + DuelClock::SHOT : duel.move_deadline_at)
      seats[:opponent].update!(status: "seated", deck_token: deck.deck_token)
      enqueue_deadline(duel) if duel.move_deadline_at
    end
  end
end
