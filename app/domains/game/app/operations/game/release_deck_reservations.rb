module Game
  # Lowers `reserved` by one for every edition a player's alpha decks hold, once per edition however many decks hold it.
  # Called with the player's bank lock held, before the decks are deleted: a second call after the delete finds nothing to lower.
  module ReleaseDeckReservations
    Skipped = Data.define(:player_id, :card_season_id)

    def self.call(player_id)
      alpha = Deck.where(player_id:, recipe: nil).select(:id)
      card_season_ids = DeckCard.where(deck_id: alpha).distinct.order(:card_season_id).pluck(:card_season_id)
      held = TradeLocks.holdings(player_id, card_season_ids)
      lowered, skipped = card_season_ids.partition { held[it]&.reserved.to_i >= 1 }
      Holding.where(player_id:, card_season_id: lowered).update_all([ "reserved = reserved - 1, updated_at = ?", Time.current ]) if lowered.any?
      skipped.map { Skipped.new(player_id:, card_season_id: it) }
    end
  end
end
