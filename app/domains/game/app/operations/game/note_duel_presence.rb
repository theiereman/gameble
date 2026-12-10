module Game
  class NoteDuelPresence < ApplicationOperation
    def call(stream_key:, at: Time.current)
      seat = DuelSeatByKey.call(stream_key)
      return Success() unless seat&.status == "seated" && seat.duel.mode == "live"
      return Success() if extend_lease(seat, at) && !unnoted_departure?(seat, at)

      transaction do
        duel = Duel.lock.find(seat.duel_id)
        seats = DuelSeat.where(duel_id: duel.id).order(:id).lock.to_a
        step note_changes(duel, seats, seats.find { it.id == seat.id }, at)
      end
    end

    private

    def extend_lease(seat, at)
      DuelSeat.where(id: seat.id, away_noted: false, present_until: at..).update_all(present_until: at + DuelClock::LEASE) == 1
    end

    def unnoted_departure?(seat, at)
      DuelSeat.where(duel_id: seat.duel_id, status: "seated", away_noted: false, present_until: ...at).where.not(id: seat.id).exists?
    end

    def note_changes(duel, seats, mine, at)
      lapsed = mine.present_until.nil? || mine.present_until < at
      returned = lapsed || mine.away_noted
      gone = seats.select { it != mine && it.status == "seated" && !it.away_noted && it.present_until && it.present_until < at }
      if lapsed
        restart_or_resume_shot(duel, seats, mine, at)
        restart_turn_clock(duel, mine, at)
      end
      mine.update_columns(present_until: at + DuelClock::LEASE, away_noted: false)
      gone.each { it.update_columns(away_noted: true) }
      return Success() unless (returned || gone.any?) && duel.state == "active" && (duel.shooting? || duel.lanes?)

      duel.update_columns(move_number: duel.move_number + 1) if duel.lanes?
      publish(DuelPresenceChanged.new(data: { duel_id: duel.id }), stream_name: Operation.stream_name(mine.player_id))
    end

    def restart_or_resume_shot(duel, seats, seat, at)
      return unless duel.state == "active" && duel.shooting? && duel.shooter == seat.role

      deadline = DuelClock.new(duel, seats).deadline_on_return(seat, at)
      duel.update_columns(move_deadline_at: deadline, clock_restarted_move: duel.move_number)
      enqueue_deadline_job(duel, deadline)
    end

    def restart_turn_clock(duel, seat, at)
      return unless duel.state == "active" && duel.lanes? && duel.current_rules? && seat.present_until
      return if seat.clock_restarted_turn == duel.awaited_turn || duel.placed?(seat.role)

      deadline = [ duel.move_deadline_at, at + DuelClock::TURN ].max
      duel.update_columns(move_deadline_at: deadline)
      seat.update_columns(clock_restarted_turn: duel.awaited_turn)
      enqueue_deadline_job(duel, deadline)
    end

    def enqueue_deadline_job(duel, deadline)
      token = duel.token
      stamp = duel.job_stamp
      ActiveRecord.after_all_transactions_commit do
        DuelDeadlineJob.set(wait_until: deadline + DuelClock::JOB_DELAY).perform_later(token, stamp)
      end
    end
  end
end
