module Game
  # What one seat of a season duel sees: its own hand, both boards, the other side's hand only as a count, both piles
  # as counts, and the last revealed turn as events seen from this seat.
  class ArenaSeatView < Data.define(:token, :stream_key, :state, :practice, :deferred, :move_number, :role, :turn, :energy, :goal,
    :mine, :theirs, :ready, :committed, :other_ready, :last_turn, :deadline, :ending, :outcome, :capsule, :rating_change, :guided, :guide)
    Face = Data.define(:index, :card_id, :appid, :title, :image_url, :family, :rarity, :cost, :attack, :defence, :power, :token, :printed)
    Slot = Data.define(:number, :open, :opens_on, :edge, :face, :attack, :defence, :full)
    Family = Data.define(:family, :count, :tier, :tiers, :values)
    Side = Data.define(:role, :hand, :hand_count, :deck_count, :fatigue, :score, :slots, :families)
    Event = Data.define(:side, :slot, :kind, :amount, :face, :cause, :by)
    Arrival = Data.define(:side, :slot)
    LastTurn = Data.define(:number, :events, :gains, :arrivals, :stands)
    Committed = Data.define(:face, :slot)

    GuideStep = Data.define(:step, :card, :beside, :foe) do
      delegate :key, :act, :spot, :side, :slot, to: :step
    end

    RatingChange = Data.define(:before, :after) do
      def amount = after - before
    end

    def self.for(duel, seat, locale:)
      raise ArgumentError, "the seat is not at this duel" unless seat.duel_id == duel.id

      rules = DuelRules.arena
      board = duel.revealed_board
      role = seat.role.to_sym
      foe = rules.other(role)
      active = duel.state == "active"
      face = faces(duel, board, locale)
      own = active ? duel.placements.select { it.turn == board.turn && it.role == role.to_s } : []

      new(token: duel.token, stream_key: seat.stream_key, state: duel.state.to_sym, practice: duel.practice?, deferred: duel.deferred?,
        move_number: duel.move_number, role:, turn: (board.turn if active), energy: (board.energy if active), goal: rules::GOAL,
        mine: side(rules, board, role, face, hand: true), theirs: side(rules, board, foe, face, hand: false),
        ready: own.any?, committed: own.reject(&:no_card?).map { Committed.new(face: face.call(role, it.card_index), slot: it.lane - 1) },
        other_ready: active && duel.placements.any? { it.turn == board.turn && it.role == foe.to_s },
        last_turn: last_turn(board, role, face), deadline: (duel.move_deadline_at if active && !duel.practice?),
        ending: duel.ending&.to_sym, outcome: outcome(duel.result, role),
        capsule: (duel.capsule&.to_sym if duel.result == role.to_s), rating_change: rating_change(seat),
        guided: duel.guided?, guide: (duel.guided? && active && own.empty? ? guide(board, role, face) : []))
    end

    def self.guide(board, role, face)
      foe = DuelRules.arena.other(role)
      GuidedDuel.steps(board).map do |step|
        GuideStep.new(step:, card: (face.call(role, step.card) if step.card), beside: (face.call(role, step.beside) if step.beside),
          foe: (face.call(foe, step.foe) if step.foe))
      end
    end

    def self.faces(duel, board, locale)
      snapshots = DuelRules.arena::ROLES.index_with { duel.snapshot(it) }
      catalog = Catalog::CardFaces.call(snapshots.values.flatten.filter_map { it[:card_id] }, locale:)
      lambda do |role, index|
        entry = snapshots.fetch(role).fetch(index)
        card = board.card(role, index)
        shown = catalog[entry[:card_id]]
        Face.new(index:, card_id: entry[:card_id], appid: entry[:appid], title: shown&.title || DuelRules.arena::Pool.of(entry[:appid])&.title,
          image_url: shown&.image_url, family: card.family, rarity: card.rarity, cost: card.cost, attack: card.attack, defence: card.defence,
          power: card.power, token: nil, printed: shown)
      end
    end

    def self.token_face(key)
      card = DuelRules.arena::Tokens.card(key)
      Face.new(index: nil, card_id: nil, appid: nil, title: nil, image_url: nil, family: card.family, rarity: card.rarity, cost: 0,
        attack: card.attack, defence: card.defence, power: nil, token: key.to_sym, printed: nil)
    end

    def self.side(rules, board, role, face, hand:)
      standing = rules.standing(board, role)
      slots = rules::SLOTS.map do |number|
        unit = board.slots(role)[number]
        shown = unit && (unit[:token] ? token_face(unit[:token]) : face.call(role, unit[:card]))
        Slot.new(number:, open: board.over? || rules.open?(number, board.turn), opens_on: rules::OPENS_ON_TURN.fetch(number), edge: rules.edge?(number),
          face: shown, **(standing.fetch(number) || { attack: nil, defence: nil, full: nil }))
      end
      Side.new(role:, hand: (hand ? board.hand(role).map { face.call(role, it) } : []), hand_count: board.hand(role).size,
        deck_count: board.deck(role).size, fatigue: (board.next_fatigue(role) if board.deck(role).empty?), score: board.scores.fetch(role),
        slots:, families: families(rules, board, role))
    end

    def self.families(rules, board, role)
      counts = rules::Families.counts(board.slots(role), ->(unit) { board.unit_card(role, unit) })
      rules::FAMILIES.map do |family|
        synergy = rules::Families.synergy(family)
        count = counts.fetch(family, 0)
        Family.new(family:, count:, tier: rules::Families.tier(family, count), tiers: synergy.tiers, values: synergy.values)
      end
    end

    def self.last_turn(board, role, face)
      turn = board.turns.last
      return unless turn

      seen = ->(of) { of == role ? :mine : :theirs }
      events = turn.events.map do |event|
        Event.new(side: seen.call(event.role), slot: event.slot, kind: event.kind, amount: event.amount, face: event_face(event, face),
          cause: event.cause, by: event.by)
      end
      arrivals = turn.placements.flat_map { |of, placed| (placed || []).map { Arrival.new(side: seen.call(of), slot: it.slot) } }
      LastTurn.new(number: turn.number, events:, gains: { mine: turn.gains.fetch(role), theirs: turn.gains.fetch(DuelRules.arena.other(role)) },
        arrivals:, stands: { mine: turn.stands.of(role), theirs: turn.stands.of(DuelRules.arena.other(role)) })
    end

    def self.event_face(event, face)
      return unless %i[out power upkeep].include?(event.kind) && event.card

      event.card.is_a?(Integer) ? face.call(event.role, event.card) : token_face(event.card)
    end

    def self.rating_change(seat) = (RatingChange.new(before: seat.rating_before, after: seat.rating_after) if seat.rating_after)

    def self.outcome(result, role)
      return if result.nil?
      return :draw if result == "draw"

      result == role.to_s ? :won : :lost
    end

    def lead = mine.score - theirs.score

    def finished? = state == :finished

    def accepting_cards? = !turn.nil? && !ready
  end
end
