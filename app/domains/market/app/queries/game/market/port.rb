module Game
  module Market
    # What the market answers when the core asks through Game::MarketPort.
    module Port
      def self.current_settings = CurrentSettings.call

      def self.available(player) = Balance.call(player).available

      def self.open_listing_copies(player)
        Listing.open_now.where(seller_id: player.id).group(:card_season_id).select(:card_season_id, Arel.sql("COUNT(*) AS copies"))
      end

      def self.bell_notices(player, locale:)
        { market: MarketNotices.call(player:, locale:), orders: OrderNoticeLines.call(player:, locale:), wanted: GroupedWanted.call(player:, locale:) }
      end

      def self.export_of(player) = ExportOf.call(player)

      def self.sale_prices(listing_ids:, order_ids:)
        { listing: prices(Listing, :final_price, listing_ids), order: prices(Order, :price, order_ids) }
      end

      def self.achievement_metrics(player, metrics) = AchievementMetrics.call(player, metrics)

      def self.tied_accounts(player) = TiedAccounts.call(player)

      def self.picoin_movements = PicoinMovements.call

      def self.sale_revenue(seller_ids:, window:, excluded_buyers: {}) = SaleRevenue.call(seller_ids:, window:, excluded_buyers:)

      def self.entrusted_copies(player, window:) = LedgerEntry.where(player_id: player.id, kind: "mint", created_at: window).sum(:copies)

      def self.listings_opened(player, window:) = Listing.where(seller_id: player.id, created_at: window).count

      def self.prices(model, column, ids) = ids.empty? ? {} : model.where(id: ids).pluck(:id, column).to_h
      private_class_method :prices
    end
  end
end
