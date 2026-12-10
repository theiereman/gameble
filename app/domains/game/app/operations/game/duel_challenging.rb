module Game
  module DuelChallenging
    include DuelShooting

    private

    def answerable(duel, seats, player, move_number)
      return Failure(:challenge_over) unless duel.state == "challenged"
      return Failure(:not_your_move) unless invited?(seats, player) && duel.move_number == move_number

      DuelClock.new(duel, seats.values).due?(Time.current) ? Failure(:challenge_over) : Success()
    end

    def invited?(seats, player) = seats[:opponent].player_id == player.id && seats[:opponent].status == "invited"

    def lanes_rules? = DuelRules.in_force::KIND == :lanes

    def days_column = lanes_rules? ? :turn_days : :shot_days

    def start(duel, seats, first, deck:)
      duel.lanes? ? start_lanes(duel, deck) : start_shooting(duel, seats, first, deck)
      seats[:opponent].update!(status: "seated", deck_token: deck.deck_token, recipe: deck.recipe)
      enqueue_deadline(duel) if duel.move_deadline_at
    end

    def start_shooting(duel, seats, first, deck)
      lives = lives_for(first)
      duel.update!(state: "active", started_at: Time.current, first_caller: first.to_s, shooter: first.to_s, challenger_life: lives[:challenger],
        opponent_life: lives[:opponent], move_number: next_move(duel), move_deadline_at: duel.mode == "live" ? Time.current + DuelClock::SHOT : duel.move_deadline_at,
        opponent_cards: snapshot(deck))
      hold_seum(duel, seats)
    end

    def start_lanes(duel, deck)
      opponent_cards = snapshot(deck)
      duel.update!(state: "active", started_at: Time.current, opponent_cards:, move_number: next_move(duel),
        move_deadline_at: duel.mode == "live" ? Time.current + DuelClock::TURN : duel.move_deadline_at,
        **drawn_orders(duel.challenger_cards, opponent_cards))
    end
  end
end
