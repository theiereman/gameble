module Game
  module DuelChallenging
    include DuelTurnSteps

    private

    def answerable(duel, seats, player, move_number)
      return Failure(:challenge_over) unless duel.state == "challenged"
      return Failure(:not_your_move) unless invited?(seats, player) && duel.move_number == move_number

      DuelClock.new(duel, seats.values).due?(Time.current) ? Failure(:challenge_over) : Success()
    end

    def eligible_opponent(player, other, at: Time.current)
      current = Accounts::Player.where(id: [ player.id, other&.id ].compact).index_by(&:id)
      fresh_other = current[other&.id]
      return Failure(:not_a_friend) unless fresh_other
      return Failure(:friend_removed) if fresh_other.removed?
      return Failure(:not_a_friend) unless DuelEligibility.allowed?(player, fresh_other, at:)

      if !ProfileAccess.open_to_friends?(current[player.id]) then Failure(:own_duels_closed)
      elsif !ProfileAccess.open_to_friends?(fresh_other) then Failure(:friend_duels_closed)
      else Success(fresh_other)
      end
    end

    def invited?(seats, player) = seats[:opponent].player_id == player.id && seats[:opponent].status == "invited"

    def start(duel, seats, deck:)
      opponent_cards = snapshot(deck)
      duel.update!(state: "active", started_at: Time.current, opponent_cards:, move_number: next_move(duel),
        move_deadline_at: duel.mode == "live" ? Time.current + DuelClock::TURN : duel.move_deadline_at,
        **drawn_orders(duel.challenger_cards, opponent_cards))
      seats[:opponent].update!(status: "seated", deck_token: deck.deck_token, recipe: deck.recipe)
      enqueue_deadline(duel) if duel.move_deadline_at
    end
  end
end
