module Game
  module TradeLocks
    Copies = Data.define(:card_season_id, :quantity, :reserved) do
      def free = [ quantity - reserved, 0 ].max
    end

    def self.players(*player_ids)
      player_ids.uniq.sort.each { |player_id| BankLock.acquire(player_id) }
    end

    # The player's copies of these card seasons, read under the row locks the lock order asks for, by card season.
    def self.copies(player_id, card_season_ids)
      LockedHoldings.of(player_id, card_season_ids).transform_values { Copies.new(card_season_id: it.card_season_id, quantity: it.quantity, reserved: it.reserved) }
    end
  end
end
