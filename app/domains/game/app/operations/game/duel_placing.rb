module Game
  # How a seat's placement of a turn is checked, written and closed, whoever places: a player or the practice bot.
  module DuelPlacing
    include DuelTurnSteps

    private

    def placement_of(duel, turn, role) = duel.placements.select { it.turn == turn && it.role == role.to_s }

    def awaiting(duel, turn)
      return Failure(:superseded) unless duel.current_rules?

      duel.state == "active" && turn == duel.revealed_turns + 1 ? Success() : Failure(:turn_over)
    end

    def placeable(duel, role, cards)
      rules = DuelRules.for(duel.rules_version)
      board = duel.revealed_board
      refusal = if duel.arena?
        rules.refusal(board, role, cards.map { rules::Placement.new(card: it[:card], slot: it[:slot]) })
      else
        rules.refusal(board, rules.hand(board, role, duel.draw_order(role)), role, cards.map { rules::Placement.new(card: it[:card], lane: it[:lane]) })
      end
      refusal ? Failure(refusal) : Success()
    end

    def place_turn(duel, seats, turn, role, cards)
      write_placement(duel, turn, role, cards)
      return reveal(duel, seats) if placement_of(duel, turn, DuelRules.for(duel.rules_version).other(role)).any?

      duel.update!(move_number: next_move(duel))
      DuelNotice.leave(duel, seats.fetch(role))
      extend_first_turn(duel, seats) if duel.deferred? && duel.revealed_turns.zero?
      publish(DuelCardsPlaced.new(data: { duel_id: duel.id, role: role.to_s, turn: }), stream_name: Operation.stream_name(seats.fetch(role).player_id))
    end

    def extend_first_turn(duel, seats)
      deadline = DuelClock.new(duel, seats.values).first_turn_deadline
      return if deadline <= duel.move_deadline_at

      duel.update!(move_deadline_at: deadline)
      enqueue_deadline(duel)
    end

    def write_placement(duel, turn, role, cards)
      (cards.presence || [ { card: nil, lane: nil } ]).each.with_index(1) do |placed, position|
        DuelPlacement.create!(duel:, turn:, role: role.to_s, position:, card_index: placed[:card], lane: stored_lane(duel, placed))
      end
      duel.placements.reload
    end

    def stored_lane(duel, placed) = duel.arena? ? placed[:slot]&.+(1) : placed[:lane]
  end
end
