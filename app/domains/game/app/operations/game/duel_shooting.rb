module Game
  # What every shot of a version-2 duel does, whoever shoots: the engine applies it, a row records it, the duel moves on.
  module DuelShooting
    include DuelTurnSteps

    BOT_DELAY = DuelClock::BOT_TURN
    BOT_ROLE = :opponent

    private

    def engine = DuelRules.shooting

    def lives_for(first) = { first => engine::FIRST_LIFE, engine.other(first) => engine::SECOND_LIFE }

    def shooting_duel(duel, seats, move_number)
      return Failure(:duel_over) unless duel.state == "active" && duel.shooting?
      return Failure(:superseded) unless duel.current_rules?

      duel.move_number == move_number ? Success() : Failure(:not_your_move)
    end

    def open_duel(token)
      duel = Duel.find_by(token:)
      duel&.shooting? ? Success(duel) : Failure(:duel_not_found)
    end

    def seat_role(seats, player) = seats.find { |_role, seat| seat.player_id == player.id }&.first

    def drawn_shot(state, role, card, target, seum: false)
      foe = engine.other(role)
      attacker = state.hand(role).include?(card) && state.card(role, card)
      defender = target.is_a?(Integer) && state.front_row(foe).include?(target) && state.card(foe, target)
      roll = SecureRandom.random_number(engine.hit_range(attacker, defender)) if attacker && defender
      engine::Shot.new(shooter: role, card:, target:, roll:, seum: seum && !roll.nil?)
    end

    def play(duel, seats, shot, token: nil)
      state = duel.engine_state
      after = step apply(state, shot)
      row = duel.shots.create!(row_attributes(state, after, shot, token, number: next_move(duel)))
      spend_seum(duel, seats.fetch(shot.shooter)) if shot.seum
      conclude(duel, seats, after, shot)
      row
    end

    def conclude(duel, seats, after, shot = nil)
      attributes = duel_attributes(duel, after, shot)
      if after.over?
        step settle_seum(duel, seats, after.winner)
        step finish(duel, seats, ending: after.ending, winner: after.winner, attributes:)
      else
        duel.update!(attributes)
        step turn_published(DuelShotPlayed, duel, seats)
      end
      enqueue_bot(duel) if bot_to_shoot?(duel, after)
      enqueue_deadline(duel) if duel.move_deadline_at && !bot_to_shoot?(duel, after)
    end

    def overdue(duel, seats, action) = DuelClock.new(duel, seats.values).action(Time.current) == action ? Success() : Failure(:not_due)

    def apply(state, shot)
      Success(engine.apply(state, shot))
    rescue engine::IllegalShot => error
      Failure(error.code)
    end

    def row_attributes(state, after, shot, token, number:)
      base = { number:, shooter: shot.shooter.to_s, token:, challenger_life_after: life(after, :challenger),
        opponent_life_after: life(after, :opponent), passed: shot.pass? }
      return base if shot.pass?

      attacker = state.card(shot.shooter, shot.card)
      target = shot.target && state.card(engine.other(shot.shooter), shot.target)
      base.merge(card_index: shot.card, target_index: shot.target, attack: attacker.attack, defence: target&.defence, roll: shot.roll,
        seum: shot.seum, hit: after.last.hit, damage: after.last.damage, riposte: after.last.riposte)
    end

    def next_deadline(duel, after, shot)
      return if after.over?
      return Time.current + BOT_DELAY if bot_to_shoot?(duel, after)

      return Time.current + duel.shot_days.days if duel.mode == "deferred"

      Time.current + DuelClock::SHOT + (shot && !shot.pass? ? DuelClock::STAGING : 0.seconds) if duel.mode == "live"
    end

    def duel_attributes(duel, after, shot)
      { challenger_life: life(after, :challenger), opponent_life: life(after, :opponent), shooter: after.shooter.to_s,
        move_number: next_move(duel), move_deadline_at: next_deadline(duel, after, shot) }
    end

    def life(state, role) = [ state.lives.fetch(role), 0 ].max

    def bot_to_shoot?(duel, after) = duel.practice? && !after.over? && after.shooter == BOT_ROLE
  end
end
