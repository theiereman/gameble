module Game
  # Lowers `reserved` by one for every edition a player's decks hold, once per edition however many decks hold it.
  # Run it once: a second run lowers the copies a trade or a listing reserves.
  module ReleaseDeckReservations
    Skipped = Data.define(:player_id, :card_season_id)

    def self.call
      Deck.distinct.order(:player_id).pluck(:player_id).flat_map { release(it) }
    end

    def self.release(player_id)
      Holding.transaction do
        BankLock.acquire(player_id)
        card_season_ids = DeckCard.where(deck_id: Deck.where(player_id:).select(:id)).distinct.order(:card_season_id).pluck(:card_season_id)
        held = TradeLocks.holdings(player_id, card_season_ids)
        lowered, skipped = card_season_ids.partition { held[it]&.reserved.to_i >= 1 }
        Holding.where(player_id:, card_season_id: lowered).update_all([ "reserved = reserved - 1, updated_at = ?", Time.current ]) if lowered.any?
        skipped.map { Skipped.new(player_id:, card_season_id: it) }
      end
    end
    private_class_method :release
  end
end
