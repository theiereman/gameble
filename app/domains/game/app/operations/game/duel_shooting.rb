module Game
  # What every shot of a version-2 duel does, whoever shoots: the engine applies it, a row records it, the duel moves on.
  module DuelShooting
    include DuelSteps
    include DuelPot
    include DuelSeumGauges

    BOT_DELAY = 1.second
    BOT_ROLE = :opponent

    private

    def engine = DuelRules.shooting

    def startable = DuelRules.in_force::KIND == :shooting ? Success() : Failure(:duel_start_unavailable)

    def lives_for(first) = { first => engine::FIRST_LIFE, engine.other(first) => engine::SECOND_LIFE }

    def snapshot(deck)
      deck.card_season_ids.zip(deck.cards).map { |id, card| { card_season_id: id, attack: card.attack, defence: card.defence } }
    end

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
      closing = after.over?
      attributes = duel_attributes(duel, after, shot)
      attributes[:capsule] = DuelCapsule.award(duel, seats, after, attributes[:ended_at]) if closing
      duel.update!(attributes)
      step settle_stakes(duel, seats, after.winner) if closing
      step settle_seum(duel, seats, after.winner) if closing
      leave(seats) if closing
      step shot_published(closing ? DuelFinished : DuelShotPlayed, duel, seats)
      release_deleted(seats) if closing
      enqueue_bot(duel) if bot_to_shoot?(duel, after)
      enqueue_deadline(duel) if duel.move_deadline_at && !bot_to_shoot?(duel, after)
    end

    def overdue(duel, seats, action) = DuelClock.new(duel, seats.values).action(Time.current) == action ? Success() : Failure(:not_due)

    def shot_published(event, duel, seats)
      data = { duel_id: duel.id, challenger_id: seats[:challenger].player_id, opponent_id: seats[:opponent].player_id }
      data[:trade_id] = duel.trade_id if duel.trade_id
      DuelNotice.follow(duel, seats)
      publish(event.new(data:), stream_name: Operation.stream_name(seats[:challenger].player_id))
    end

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
      moved = { challenger_life: life(after, :challenger), opponent_life: life(after, :opponent), shooter: after.shooter.to_s,
        move_number: next_move(duel), move_deadline_at: next_deadline(duel, after, shot) }
      return moved unless after.over?

      moved.merge(state: "finished", ending: after.ending.to_s, result: after.winner.to_s, ended_at: Time.current)
    end

    def life(state, role) = [ state.lives.fetch(role), 0 ].max

    def bot_to_shoot?(duel, after) = duel.practice? && !after.over? && after.shooter == BOT_ROLE

    def enqueue_deadline(duel)
      token = duel.token
      move_number = duel.move_number
      at = duel.move_deadline_at + DuelClock::JOB_DELAY
      ActiveRecord.after_all_transactions_commit { DuelDeadlineJob.set(wait_until: at).perform_later(token, move_number) }
      enqueue_reminder(duel) if duel.deferred? && duel.state == "active"
    end

    def enqueue_reminder(duel)
      token = duel.token
      move_number = duel.move_number
      at = duel.move_deadline_at - DuelClock::REMINDER
      ActiveRecord.after_all_transactions_commit { DuelReminderJob.set(wait_until: at).perform_later(token, move_number) }
    end

    def enqueue_bot(duel)
      token = duel.token
      move_number = duel.move_number
      ActiveRecord.after_all_transactions_commit { DuelBotJob.set(wait: BOT_DELAY).perform_later(token, move_number) }
    end
  end
end
