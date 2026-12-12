module Game
  # A step for another domain's handler: a sale the feed shows is recorded for its buyer; `settings` answers feed_threshold_multiple and minimum_price.
  module RecordSale
    def self.call(buyer_id:, card_season_id:, price:, settings:, at:, listing_id: nil, order_id: nil)
      rarity = Catalog::Rarity::TIERS.key(Catalog::CardSeasonFacts.call.where(id: card_season_id).pick(:rarity)&.to_sym)
      return unless rarity && notable?(rarity, price, settings)

      row = { kind: "sale", player_id: buyer_id, listing_id:, order_id:, card_season_id:, rarity:, notable: true,
        occurred_at: at, created_at: at, updated_at: at }
      unique_by = order_id ? :index_game_feed_entries_one_sale_per_order : :index_game_feed_entries_one_sale_per_listing
      FeedEntry.insert_all([ row ], unique_by:, record_timestamps: false)
    end

    def self.notable?(rarity, price, settings)
      rarity >= FeedEntry::NOTABLE_TIER ||
        price >= settings.feed_threshold_multiple * settings.minimum_price(Catalog::Rarity::TIERS.fetch(rarity))
    end
    private_class_method :notable?
  end
end
