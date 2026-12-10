module Game
  class LanesDuelView < Data.define(:token, :stream_key, :state, :practice, :move_number, :role, :turn, :budget, :most_cards_a_turn,
    :lane_places, :turn_count, :hand_size, :mine, :theirs, :lanes, :turns, :board, :committed, :other_ready, :deadline, :away_until, :empty_turn_warning, :ending, :outcome)
    Face = Data.define(:index, :attack, :defence, :full_defence, :cost, :card, :reviews)
    # `pile` is the viewer's own cards left to draw, in title order so that it tells nothing of the draw order; empty for the other side.
    Side = Data.define(:role, :hand, :pile, :pile_count, :score, :cards_out)
    Lane = Data.define(:number, :mine, :theirs, :mine_dealt, :theirs_dealt, :figure)
    Placed = Data.define(:card, :lane)
    Wear = Data.define(:card, :before, :after)
    Strike = Data.define(:number, :mine_attack, :theirs_attack, :mine_defence, :theirs_defence, :mine_dealt, :theirs_dealt,
      :mine_cards, :theirs_cards)
    # `drawn` is the viewer's own cards drawn after the turn; `standing_before` what each lane would have dealt, as [mine, theirs],
    # with only the viewer's cards of the turn added to the board. `their_hand` is the other seat's hand as the turn opened.
    Turn = Data.define(:number, :unseen, :mine, :theirs, :lanes, :drawn, :standing_before, :their_hand)

    def self.for(duel, seat, locale: nil)
      raise ArgumentError, "the seat is not at this duel" unless seat.duel_id == duel.id

      rules = DuelRules.for(duel.rules_version)
      board = duel.revealed_board
      role = seat.role.to_sym
      foe = rules.other(role)
      active = duel.state == "active"
      hands = rules::ROLES.index_with { rules.hand(board, it, duel.draw_order(it)) }
      piles = { role => undrawn(board, role, hands.fetch(role)), foe => [] }
      face = faces(duel, board, hands, piles, locale)
      awaited = active ? duel.placements.select { it.turn == board.turn } : []
      own = awaited.select { it.role == role.to_s }
      other_ready = awaited.any? { it.role == foe.to_s }

      new(token: duel.token, stream_key: seat.stream_key, state: duel.state.to_sym, practice: duel.practice?,
        move_number: duel.move_number, role:, turn: (board.turn if active), budget: (board.budget if active),
        most_cards_a_turn: rules::MOST_CARDS_A_TURN, lane_places: rules::LANE_PLACES, turn_count: rules::TURNS, hand_size: rules::HAND,
        mine: side(board, role, hands, piles, face), theirs: side(board, foe, hands, piles, face),
        lanes: lanes(rules, board, role, foe, face),
        turns: journal(rules, board, role, foe, face, [ role, foe ].map { duel.draw_order(it) }, seat.seen_turn), board:,
        committed: (committed(own, role, face) if own.any?), other_ready:,
        deadline: (duel.move_deadline_at if active && !duel.practice?),
        away_until: (duel.clock.away_until(foe) unless other_ready),
        empty_turn_warning: active && warned?(duel, board, role),
        ending: duel.ending&.to_sym, outcome: outcome(duel.result, role))
    end

    # A live duel is lost on empty turns in a row; a deferred one counts them all, so its warning stays.
    def self.warned?(duel, board, role)
      empty = board.empty_turns.fetch(role)
      duel.deferred? ? empty.any? : empty.last == board.revealed_turns
    end

    def self.faces(duel, board, hands, piles, locale)
      snapshots = hands.keys.index_with { duel.snapshot(it) }
      shown = hands.flat_map { |of, hand| (hand + board.placed(of) + piles.fetch(of)).map { snapshots.fetch(of).fetch(it)[:card_season_id] } }
      cards = locale ? Catalog::CardViews.call(shown, locale:).transform_values { it.with(card_id: nil) } : {}
      reviews = locale ? Catalog::ReviewFigures.call(shown) : {}
      lambda do |of, index, defence = board.defence_left(of, index)|
        card = board.card(of, index)
        season_id = snapshots.fetch(of).fetch(index)[:card_season_id]
        Face.new(index:, attack: card.attack, defence:, full_defence: card.play_defence, cost: card.cost, card: cards[season_id],
          reviews: reviews[season_id])
      end
    end

    def self.undrawn(board, role, hand) = (0...board.cards.fetch(role).size).to_a - board.placed(role) - hand

    def self.side(board, role, hands, piles, face)
      hand = hands.fetch(role)
      pile = piles.fetch(role).map { face.call(role, it) }.sort_by { [ I18n.transliterate(it.card&.title.to_s).downcase, it.index ] }
      Side.new(role:, hand: hand.map { face.call(role, it) }, pile:,
        pile_count: board.cards.fetch(role).size - board.placed(role).size - hand.size,
        score: board.scores.fetch(role), cards_out: board.cards_out(role))
    end

    def self.lanes(rules, board, role, foe, face)
      rules.standing(board).zip(rules::LANES).map do |dealt, number|
        mine_dealt, theirs_dealt = dealt.values_at(role, foe)
        Lane.new(number:, mine: board.lane(role, number).map { face.call(role, it) },
          theirs: board.lane(foe, number).map { face.call(foe, it) }, mine_dealt:, theirs_dealt:, figure: mine_dealt - theirs_dealt)
      end
    end

    def self.journal(rules, board, role, foe, face, orders, seen_turn)
      order, foe_order = orders
      drawn = drawn_by_turn(rules, board, role, order)
      board.turns.map.with_index do |turn, played|
        opened = opened_before(rules, board, played)
        Turn.new(number: turn.number, unseen: turn.number > seen_turn, mine: placed(board, turn, role, face),
          theirs: placed(board, turn, foe, face), lanes: turn.lanes.map.with_index(1) { |struck, number| strike(struck, number, role, foe, face) },
          drawn: drawn.fetch(played), standing_before: standing_before(rules, board, opened, role, foe, played),
          their_hand: rules.hand(opened, foe, foe_order).map { face.call(foe, it, board.card(foe, it).play_defence) })
      end.reverse
    end

    def self.drawn_by_turn(rules, board, role, order)
      drawn_from = rules::HAND
      board.turns.map do |turn|
        count = turn.placements.fetch(role).to_a.size
        order.slice(drawn_from, count).to_a.tap { drawn_from += count }
      end
    end

    def self.opened_before(rules, board, played)
      rules.replay(rules.start(mode: board.mode, **board.cards), board.turns.first(played).map(&:placements))
    end

    def self.standing_before(rules, board, opened, role, foe, played)
      own = board.turns.fetch(played).placements.fetch(role).to_a
      joined = rules::LANES.map { |number| opened.lane(role, number) + own.select { it.lane == number }.map(&:card) }
      rules.standing(opened.with(lanes: opened.lanes.merge(role => joined))).map { it.values_at(role, foe) }
    end

    def self.placed(board, turn, role, face)
      turn.placements.fetch(role)&.map { Placed.new(card: face.call(role, it.card, board.card(role, it.card).play_defence), lane: it.lane) }
    end

    def self.strike(strike, number, role, foe, face)
      worn = ->(of) { strike.wear.fetch(of).map { Wear.new(card: face.call(of, it.card, it.before), before: it.before, after: it.after) } }
      Strike.new(number:, mine_attack: strike.attack.fetch(role), theirs_attack: strike.attack.fetch(foe),
        mine_defence: strike.defence.fetch(role), theirs_defence: strike.defence.fetch(foe),
        mine_dealt: strike.dealt.fetch(role), theirs_dealt: strike.dealt.fetch(foe),
        mine_cards: worn.call(role), theirs_cards: worn.call(foe))
    end

    def self.committed(rows, role, face)
      rows.reject(&:no_card?).map { Placed.new(card: face.call(role, it.card_index), lane: it.lane) }
    end

    def self.outcome(result, role)
      case result
      when nil then nil
      when "draw" then :draw
      when role.to_s then :win
      else :loss
      end
    end

    private_class_method :warned?, :faces, :undrawn, :side, :lanes, :journal, :drawn_by_turn, :opened_before, :standing_before, :placed, :strike, :committed, :outcome
  end
end
