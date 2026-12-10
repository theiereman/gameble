module Game
  # The only way a duel reaches a player, a page, a stream or the bot: what one seat may see. The other queue's order
  # stays on the server: only the hand of the other side is shown, with the count of what waits behind it.
  class DuelView < Data.define(:token, :stream_key, :state, :practice, :move_number, :role, :shooter, :mine, :theirs, :options, :journal,
    :outcome, :ending, :last_shot_number, :deadline, :away_until, :seum_ready)
    Face = Data.define(:index, :attack, :defence, :card)
    Side = Data.define(:role, :life, :max_life, :passes, :hand, :queue, :queue_count)
    Entry = Data.define(:number, :mine, :pass, :card, :target, :hit, :chance_percent, :damage, :riposte, :mine_life, :theirs_life)

    ROLES = DuelRules.shooting::ROLES

    def self.for(duel, seat, locale: nil)
      raise ArgumentError, "the seat is not at this duel" unless seat.duel_id == duel.id
      return VersionOneDuelView.for(duel, seat) if duel.kind == :rounds
      return ChallengeView.for(duel, seat, locale:) unless duel.started?
      return LanesDuelView.for(duel, seat, locale:) if duel.lanes?

      role = seat.role.to_sym
      state = duel.engine_state
      shots = duel.shots.to_a
      cards = Catalog::CardViews.call(seen_card_season_ids(duel, state, shots, role), locale:) if locale
      face = ->(of, index) { snapshot_face(duel.snapshot(of), index, cards) }
      of(state:, role:, face:, token: duel.token, stream_key: seat.stream_key, status: duel.state.to_sym, practice: duel.practice?,
        move_number: duel.move_number, first_shooter: duel.first_caller.to_sym, shots:, result: duel.result,
        deadline: clock_deadline(duel), away_until: duel.clock.away_until(DuelRules.shooting.other(role)), seum_ready: seat.seum_ready)
    end

    def self.of(state:, role:, face:, first_shooter: :challenger, token: nil, stream_key: nil, status: :active, practice: false,
      move_number: 0, shots: [], result: nil, deadline: nil, away_until: nil, seum_ready: false)
      foe = DuelRules.shooting.other(role)
      new(token:, stream_key:, state: status, practice:, move_number:, role:, shooter: state.shooter,
        mine: side(state, role, first_shooter, face, queue: true), theirs: side(state, foe, first_shooter, face, queue: false),
        options: state.over? || state.shooter != role ? [] : DuelRules.shooting.figures(state, role),
        journal: shots.reverse.map { entry(it, role, face) }, outcome: outcome(result, role), ending: state.ending, last_shot_number: shots.size,
        deadline:, away_until:, seum_ready:)
    end

    def self.side(state, role, first_shooter, face, queue:)
      remaining = state.remaining.fetch(role)
      hand = remaining.first(DuelRules.shooting::HAND)
      waiting = remaining.drop(hand.size)
      Side.new(role:, life: state.lives.fetch(role), max_life: role == first_shooter ? DuelRules.shooting::FIRST_LIFE : DuelRules.shooting::SECOND_LIFE,
        passes: state.passes.fetch(role), hand: hand.map { face.call(role, it) }, queue: queue ? waiting.map { face.call(role, it) } : [],
        queue_count: waiting.size)
    end

    def self.entry(shot, viewer, face)
      shooter = shot.shooter.to_sym
      foe = DuelRules.shooting.other(shooter)
      lives = { challenger: shot.challenger_life_after, opponent: shot.opponent_life_after }
      mine_life, theirs_life = lives.values_at(viewer, DuelRules.shooting.other(viewer))
      return Entry.new(number: shot.number, mine: shooter == viewer, pass: true, card: nil, target: nil, hit: nil, chance_percent: nil,
        damage: nil, riposte: nil, mine_life:, theirs_life:) if shot.passed

      Entry.new(number: shot.number, mine: shooter == viewer, pass: false, card: face.call(shooter, shot.card_index),
        target: shot.target_index && face.call(foe, shot.target_index), hit: shot.hit, chance_percent: percent(shot), damage: shot.damage,
        riposte: shot.riposte, mine_life:, theirs_life:)
    end

    def self.percent(shot) = shot.target_index ? (100.0 * shot.attack / (shot.attack + shot.defence)).round : 100

    def self.clock_deadline(duel) = (duel.clock.deadline if duel.state == "active" && duel.mode == "live")

    def self.outcome(result, role)
      case result
      when nil then nil
      when "draw" then :draw
      when role.to_s then :win
      else :loss
      end
    end

    def self.snapshot_face(snapshot, index, cards)
      row = snapshot.fetch(index)
      Face.new(index:, attack: row[:attack], defence: row[:defence], card: cards&.dig(row[:card_season_id]))
    end

    def self.seen_card_season_ids(duel, state, shots, role)
      foe = DuelRules.shooting.other(role)
      seen = { role => state.remaining.fetch(role).to_a, foe => state.hand(foe) }
      shots.each do |shot|
        shooter = shot.shooter.to_sym
        seen[shooter] += [ shot.card_index ] if shot.card_index
        seen[DuelRules.shooting.other(shooter)] += [ shot.target_index ] if shot.target_index
      end
      ROLES.flat_map { |of| seen.fetch(of).uniq.map { |index| duel.snapshot(of).fetch(index)[:card_season_id] } }
    end

    def my_turn? = state == :active && shooter == role

    def over? = !ending.nil?

    private_class_method :clock_deadline, :side, :entry, :percent, :outcome, :snapshot_face, :seen_card_season_ids
  end
end
