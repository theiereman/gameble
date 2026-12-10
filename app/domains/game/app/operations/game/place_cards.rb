module Game
  class PlaceCards < Operation
    include DuelTurnSteps

    def call(player:, token:, turn:, cards:)
      player = step require_player(player)
      duel = step seated_duel(player, token)

      transaction do
        duel, seats = lock_duel(duel)
        role = step seated_role(seats, player)
        stored = placement_of(duel, turn, role)
        next stored if stored.any?

        step awaiting(duel, turn)
        step placeable(duel, role, cards)
        write_placement(duel, turn, role, cards)
        step close_placement(duel, seats, turn, role, player)
        placement_of(duel, turn, role)
      end
    end

    private

    def seated_role(seats, player)
      role = seats.find { |_role, seat| seat.player_id == player.id }&.first
      role ? Success(role) : Failure(:duel_not_found)
    end

    def placement_of(duel, turn, role) = duel.placements.select { it.turn == turn && it.role == role.to_s }

    def awaiting(duel, turn)
      return Failure(:superseded) unless duel.current_rules?

      duel.state == "active" && turn == duel.revealed_turns + 1 ? Success() : Failure(:turn_over)
    end

    def placeable(duel, role, cards)
      rules = DuelRules.for(duel.rules_version)
      board = duel.revealed_board
      hand = rules.hand(board, role, duel.draw_order(role))
      refusal = rules.refusal(board, hand, role, cards.map { rules::Placement.new(card: it[:card], lane: it[:lane]) })
      refusal ? Failure(refusal) : Success()
    end

    def write_placement(duel, turn, role, cards)
      (cards.presence || [ { card: nil, lane: nil } ]).each.with_index(1) do |placed, position|
        DuelPlacement.create!(duel:, turn:, role: role.to_s, position:, card_index: placed[:card], lane: placed[:lane])
      end
      duel.placements.reload
    end

    def close_placement(duel, seats, turn, role, player)
      return reveal(duel, seats) if placement_of(duel, turn, DuelRules.for(duel.rules_version).other(role)).any?

      duel.update!(move_number: next_move(duel))
      publish(DuelCardsPlaced.new(data: { duel_id: duel.id, role: role.to_s, turn: }), stream_name: stream_name(player.id))
    end
  end
end
