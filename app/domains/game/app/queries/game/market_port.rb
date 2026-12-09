module Game
  # Everything the core asks of the market. It is the only core file naming the market, so the market can later move out
  # behind this interface. A slot purchase is paid through it inside the buyer's own transaction, so the price and the
  # destroyed PiCoins stay atomic with the slot.
  module MarketPort
    def self.current_settings = Market::CurrentSettings.call

    def self.available(player) = Market::Balance.call(player).available

    def self.pay_slot(player, price:, settings:)
      Market::Ledger.post(Market::Ledger::Entry.new(player_id: player.id, kind: :slot_purchase, available_delta: -price, settings_id: settings.id))
    end

    def self.open_listing_copies(player)
      Market::Listing.open_now.where(seller_id: player.id).group(:card_season_id).select(:card_season_id, Arel.sql("COUNT(*) AS copies"))
    end

    def self.bell_notices(player, locale:)
      { market: Market::MarketNotices.call(player:, locale:), orders: Market::OrderNoticeLines.call(player:, locale:), wanted: Market::GroupedWanted.call(player:, locale:) }
    end

    def self.export_of(player) = Market::ExportOf.call(player)

    def self.sale_prices(listing_ids:, order_ids:)
      { listing: prices(Market::Listing, :final_price, listing_ids), order: prices(Market::Order, :price, order_ids) }
    end

    def self.prices(model, column, ids) = ids.empty? ? {} : model.where(id: ids).pluck(:id, column).to_h
    private_class_method :prices
  end
end
