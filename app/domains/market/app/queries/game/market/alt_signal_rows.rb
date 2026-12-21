module Game
  module Market
    module AltSignalRows
      Row = Data.define(:signal, :account, :other_account, :facts)
      TieRow = Data.define(:signal, :account, :other_account, :facts, :decision)

      def self.call
        signals = AltSignal.all.to_a
        players = players_by_id(signals.flat_map { [ it.account_id, it.other_account_id ] })
        signals.sort_by { [ AltSignals::SIGNALS.index(it.signal), players.fetch(it.account_id).persona_name.to_s.downcase, it.id ] }
          .map { Row.new(signal: it.signal, account: players.fetch(it.account_id), other_account: players[it.other_account_id], facts: it.facts) }
      end

      def self.ties
        ties = TiedAccount.all.to_a
        players = players_by_id(ties.flat_map { [ it.low_account_id, it.high_account_id ] })
        decisions = TieReview.pluck(:low_account_id, :high_account_id, :decision).to_h { |low, high, decision| [ [ low, high ], decision ] }
        ties.sort_by { [ AltSignals::TYING.index(it.signal), players.fetch(it.low_account_id).persona_name.to_s.downcase, it.id ] }
          .map do
            TieRow.new(signal: it.signal, account: players.fetch(it.low_account_id), other_account: players.fetch(it.high_account_id), facts: it.facts,
              decision: decisions[[ it.low_account_id, it.high_account_id ]])
          end
      end

      def self.refreshed_at = AltSignal.maximum(:refreshed_at)

      def self.players_by_id(ids) = Accounts::PlayersById.call(ids.compact.uniq).index_by(&:id)
      private_class_method :players_by_id
    end
  end
end
