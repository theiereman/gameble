module Game
  # The only way a duel reaches a player, a page, a stream or the bot: what one seat may see.
  class DuelView < Data.define(:token, :practice, :role, :mine, :theirs, :journal, :outcome, :ending)
    Face = Data.define(:index, :attack, :defence, :card)
    Side = Data.define(:role, :life, :max_life)
    Entry = Data.define(:number, :mine, :pass, :card, :target, :hit, :chance_percent, :damage, :riposte, :mine_life, :theirs_life)

    def self.for(duel, seat, locale: nil)
      raise ArgumentError, "the seat is not at this duel" unless seat.duel_id == duel.id
      return VersionOneDuelView.for(duel, seat) if duel.kind == :rounds
      return ChallengeView.for(duel, seat, locale:) unless duel.started?
      return LanesDuelView.for(duel, seat, locale:) if duel.lanes?

      shooting(duel, seat.role.to_sym, locale)
    end

    def self.shooting(duel, role, locale)
      state = duel.engine_state
      shots = duel.shots.to_a
      cards = locale ? Catalog::CardViews.call(shot_card_season_ids(duel, shots), locale:) : {}
      face = ->(of, index) { snapshot_face(duel.snapshot(of), index, cards) }
      new(token: duel.token, practice: duel.practice?, role:, mine: side(state, role, duel.first_caller.to_sym),
        theirs: side(state, DuelRules.other(role), duel.first_caller.to_sym), journal: shots.reverse.map { entry(it, role, face) },
        outcome: outcome(duel.result, role), ending: state.ending)
    end

    def self.side(state, role, first_shooter)
      rules = DuelRules.shooting
      Side.new(role:, life: state.lives.fetch(role), max_life: role == first_shooter ? rules::FIRST_LIFE : rules::SECOND_LIFE)
    end

    def self.entry(shot, viewer, face)
      shooter = shot.shooter.to_sym
      lives = { challenger: shot.challenger_life_after, opponent: shot.opponent_life_after }
      mine_life, theirs_life = lives.values_at(viewer, DuelRules.other(viewer))
      return Entry.new(number: shot.number, mine: shooter == viewer, pass: true, card: nil, target: nil, hit: nil, chance_percent: nil,
        damage: nil, riposte: nil, mine_life:, theirs_life:) if shot.passed

      Entry.new(number: shot.number, mine: shooter == viewer, pass: false, card: face.call(shooter, shot.card_index),
        target: shot.target_index && face.call(DuelRules.other(shooter), shot.target_index), hit: shot.hit, chance_percent: percent(shot),
        damage: shot.damage, riposte: shot.riposte, mine_life:, theirs_life:)
    end

    def self.percent(shot) = shot.target_index ? (100.0 * shot.attack / (shot.attack + shot.defence)).round : 100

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
      Face.new(index:, attack: row[:attack], defence: row[:defence], card: cards[row[:card_season_id]])
    end

    def self.shot_card_season_ids(duel, shots)
      shots.reject(&:passed).flat_map do |shot|
        shooter = shot.shooter.to_sym
        [ [ shooter, shot.card_index ], [ DuelRules.other(shooter), shot.target_index ] ]
      end.uniq.filter_map { |of, index| index && duel.snapshot(of).fetch(index)[:card_season_id] }
    end

    private_class_method :shooting, :side, :entry, :percent, :outcome, :snapshot_face, :shot_card_season_ids
  end
end
