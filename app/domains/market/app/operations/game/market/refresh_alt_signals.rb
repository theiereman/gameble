module Game
  module Market
    class RefreshAltSignals < ApplicationOperation
      def call(now: Time.current)
        detected = AltSignals.call(now:)
        ties = ties(detected, now)

        transaction do
          before = TiedAccount.undecided.distinct.pluck(:low_account_id, :high_account_id)
          AltSignal.delete_all
          AltSignal.insert_all!(detected.map { row(it, now) }) unless detected.empty?
          TiedAccount.delete_all
          TiedAccount.insert_all!(ties) unless ties.empty?
          step announce_undecided_change(before, ties)
        end
        detected.size
      end

      private

      def announce_undecided_change(before, ties)
        after = ties.map { [ it[:low_account_id], it[:high_account_id] ] }.uniq - TieReview.pairs
        appeared, disappeared = after - before, before - after
        return Success() if appeared.empty? && disappeared.empty?

        publish(UndecidedTiesChanged.new(data: { appeared:, disappeared: }), stream_name: TieReviewing::STREAM)
      end

      def row(signal, now)
        { account_id: signal.account_id, signal: signal.signal, other_account_id: signal.other_account_id, facts: signal.facts, refreshed_at: now }
      end

      def ties(detected, now)
        tying = detected.select { AltSignals::TYING.include?(it.signal) }
        tying.group_by { [ it.pair, it.signal ] }.map do |(pair, signal), both_ways|
          facts = both_ways.map(&:facts).reduce { |one, other| one.merge(other) { |_, a, b| a + b } }
          { low_account_id: pair.first, high_account_id: pair.last, signal:, facts:, refreshed_at: now }
        end
      end
    end
  end
end
