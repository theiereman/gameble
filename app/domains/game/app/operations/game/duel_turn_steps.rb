module Game
  module DuelTurnSteps
    include DuelSteps
    include DuelPot

    Ending = Data.define(:ending, :winner)

    private

    def season_duels? = DuelRules.in_force::KIND == :arena

    def frozen_deck(player, deck_token)
      season_duels? ? FrozenArenaDeck.for(player, deck_token:) : FrozenDeck.for(player, deck_token:)
    end

    def snapshot(deck)
      return deck.cards if deck.is_a?(FrozenArenaDeck::Frozen)

      deck.card_season_ids.zip(deck.cards).map { |id, card| { card_season_id: id, attack: card.attack, defence: card.defence } }
    end

    def drawn_order(cards) = (0...cards.size).to_a.shuffle(random: SecureRandom)

    def drawn_orders(challenger_cards, opponent_cards)
      { challenger_draw_order: drawn_order(challenger_cards), opponent_draw_order: drawn_order(opponent_cards) }
    end

    def finish(duel, seats, ending:, winner:, attributes: {})
      ended_at = Time.current
      capsule = DuelCapsule.award(duel, seats, Ending.new(ending:, winner:), ended_at)
      duel.update!(attributes.merge(state: "finished", ending: ending.to_s, result: winner.to_s, ended_at:, capsule:))
      step settle_stakes(duel, seats, winner)
      leave(seats)
      step turn_published(DuelFinished, duel, seats)
      release_deleted(seats)
      Success()
    end

    def reveal(duel, seats)
      duel.revealed_turns += 1
      board = duel.revealed_board
      attributes = revealed_attributes(duel, board)
      return finish(duel, seats, ending: board.ending, winner: board.result, attributes:) if board.over?

      duel.update!(attributes)
      step turn_published(DuelTurnRevealed, duel, seats)
      enqueue_deadline(duel) if duel.move_deadline_at && !duel.practice?
      enqueue_bot(duel) if duel.practice?
      Success()
    end

    def revealed_attributes(duel, board)
      { revealed_turns: duel.revealed_turns, move_number: next_move(duel), move_deadline_at: (next_turn_deadline(duel) unless board.over?),
        challenger_score: board.scores.fetch(:challenger), opponent_score: board.scores.fetch(:opponent),
        challenger_cards_out: board.cards_out(:challenger), opponent_cards_out: board.cards_out(:opponent) }
    end

    def next_turn_deadline(duel)
      return Time.current + DuelClock::BOT_TURN if duel.practice?

      Time.current + (duel.deferred? ? duel.turn_days.days : DuelClock::TURN + DuelClock::TURN_STAGING)
    end

    def open_turn(duel, turn)
      return Failure(:superseded) unless duel.turns? && duel.current_rules?
      return Failure(:duel_over) unless duel.state == "active"

      turn == duel.awaited_turn ? Success() : Failure(:turn_over)
    end

    def overdue(duel, seats, action) = DuelClock.new(duel, seats.values).action(Time.current) == action ? Success() : Failure(:not_due)

    def turn_published(event, duel, seats)
      data = { duel_id: duel.id, challenger_id: seats[:challenger].player_id, opponent_id: seats[:opponent].player_id }
      data[:trade_id] = duel.trade_id if duel.trade_id
      DuelNotice.follow(duel, seats)
      publish(event.new(data:), stream_name: Operation.stream_name(seats[:challenger].player_id))
    end

    def enqueue_deadline(duel)
      token = duel.token
      stamp = duel.job_stamp
      at = duel.move_deadline_at + DuelClock::JOB_DELAY
      ActiveRecord.after_all_transactions_commit { DuelDeadlineJob.set(wait_until: at).perform_later(token, stamp) }
      enqueue_reminder(duel) if duel.deferred? && duel.state == "active"
    end

    def enqueue_reminder(duel)
      token = duel.token
      stamp = duel.job_stamp
      at = duel.move_deadline_at - DuelClock::REMINDER
      ActiveRecord.after_all_transactions_commit { DuelReminderJob.set(wait_until: at).perform_later(token, stamp) }
    end

    def enqueue_bot(duel)
      token = duel.token
      stamp = duel.job_stamp
      ActiveRecord.after_all_transactions_commit { DuelBotJob.set(wait: DuelClock::BOT_TURN).perform_later(token, stamp) }
    end
  end
end
