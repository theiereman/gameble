module Game
  class NoteDuelPresence < ApplicationOperation
    def call(stream_key:, at: Time.current)
      seat = DuelSeatByKey.call(stream_key)
      return unless seat&.status == "seated" && seat.duel.mode == "live"

      returning = seat.present_until.nil? || seat.present_until < at
      seat.update_columns(present_until: at + DuelClock::LEASE)
      regrant_shot(seat, at) if returning
    end

    private

    def regrant_shot(seat, at)
      ApplicationRecord.transaction do
        duel = Duel.lock.find(seat.duel_id)
        next unless duel.state == "active" && duel.shooting? && duel.shooter == seat.role && duel.move_deadline_at < at + DuelClock::SHOT

        duel.update_columns(move_deadline_at: at + DuelClock::SHOT)
        token = duel.token
        move_number = duel.move_number
        ActiveRecord.after_all_transactions_commit do
          DuelDeadlineJob.set(wait_until: at + DuelClock::SHOT + DuelClock::JOB_DELAY).perform_later(token, move_number)
        end
      end
    end
  end
end
