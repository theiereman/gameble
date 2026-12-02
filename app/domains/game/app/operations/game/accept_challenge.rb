module Game
  class AcceptChallenge < Operation
    include DuelChallenging

    def call(player:, token:, move_number:, first: engine::ROLES[SecureRandom.random_number(engine::ROLES.size)])
      player = step require_player(player)
      duel = step seated_duel(player, token)

      transaction do
        duel, seats = lock_duel(duel)
        step answerable(duel, seats, player, move_number)
        deck = step FrozenDeck.for(player)
        start(duel, seats, deck, first)
        step duel_published(DuelChallengeAccepted, player, duel, seats)
        duel
      end
    end

    private

    def start(duel, seats, deck, first)
      lives = lives_for(first)
      duel.update!(state: "active", started_at: Time.current, first_caller: first.to_s, shooter: first.to_s, challenger_life: lives[:challenger],
        opponent_life: lives[:opponent], opponent_cards: snapshot(deck), move_number: next_move(duel), move_deadline_at: (Time.current + DuelClock::SHOT if duel.mode == "live"))
      seats[:opponent].update!(status: "seated", deck_token: deck.deck_token)
      enqueue_deadline(duel) if duel.move_deadline_at
    end
  end
end
