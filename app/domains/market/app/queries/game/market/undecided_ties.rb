module Game
  module Market
    module UndecidedTies
      Tie = Data.define(:account, :other_account, :signals, :refreshed_at)

      def self.call
        ties = TiedAccount.undecided.to_a.group_by { [ it.low_account_id, it.high_account_id ] }
        players = Accounts::PlayersById.call(ties.keys.flatten.uniq).index_by(&:id)
        ties.map do |(low, high), rows|
          Tie.new(account: players.fetch(low), other_account: players.fetch(high), signals: rows.map(&:signal).sort_by { AltSignals::TYING.index(it) },
            refreshed_at: rows.map(&:refreshed_at).max)
        end
      end
    end
  end
end
