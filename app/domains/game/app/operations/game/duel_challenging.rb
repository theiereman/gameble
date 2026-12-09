module Game
  module DuelChallenging
    include DuelShooting

    private

    def answerable(duel, seats, player, move_number)
      return Failure(:challenge_over) unless duel.state == "challenged"
      return Failure(:not_your_move) unless invited?(seats, player) && duel.move_number == move_number

      DuelClock.new(duel, seats.values).due?(Time.current) ? Failure(:challenge_over) : Success()
    end

    def befriended(player, other)
      current = Accounts::Player.where(id: [ player.id, other&.id ].compact).index_by(&:id)
      friends = Visibility.open_to_friends?(current[player.id]) && Visibility.open_to_friends?(current[other&.id])
      friends && FriendshipBetween.call(player, current[other.id]) ? Success(current[other.id]) : Failure(:not_a_friend)
    end

    def invited?(seats, player) = seats[:opponent].player_id == player.id && seats[:opponent].status == "invited"

    def start(duel, seats, first, deck: nil)
      lives = lives_for(first)
      duel.update!(state: "active", started_at: Time.current, first_caller: first.to_s, shooter: first.to_s, challenger_life: lives[:challenger],
        opponent_life: lives[:opponent], move_number: next_move(duel), move_deadline_at: duel.mode == "live" ? Time.current + DuelClock::SHOT : duel.move_deadline_at)
      duel.update!(opponent_cards: snapshot(deck)) if deck
      seats[:opponent].update!(status: "seated", deck_token: deck&.deck_token || seats[:opponent].deck_token)
      hold_seum(duel, seats)
      enqueue_deadline(duel) if duel.move_deadline_at
    end
  end
end
