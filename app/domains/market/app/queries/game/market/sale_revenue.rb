module Game
  module Market
    # What each seller made selling on the market in a window, at the gross price before the commission. A sale to one of the seller's
    # `excluded_buyers` or to an account tied to the seller counts for nothing.
    module SaleRevenue
      WITH_BUYER = "LEFT JOIN game_market_ledger_entries purchases ON purchases.kind = 'purchase' " \
               "AND (purchases.listing_id = game_market_ledger_entries.listing_id OR purchases.order_id = game_market_ledger_entries.order_id)".freeze

      def self.call(seller_ids:, window:, excluded_buyers: {})
        return {} if seller_ids.empty?

        sales = LedgerEntry.where(kind: "sale", player_id: seller_ids, created_at: window).joins(WITH_BUYER)
          .group("game_market_ledger_entries.player_id", "purchases.player_id").sum(:available_delta)
        tied = tied_pairs(sales.keys)
        counted = sales.reject do |(seller_id, buyer_id), _|
          excluded_buyers.fetch(seller_id, []).include?(buyer_id) || (buyer_id && tied.include?([ seller_id, buyer_id ].minmax))
        end
        counted.group_by { |(seller_id, _), _| seller_id }.transform_values { |rows| rows.sum(&:last) }
      end

      def self.tied_pairs(seller_buyer_pairs)
        pairs = seller_buyer_pairs.select(&:last).map(&:minmax)
        return Set.new if pairs.empty?

        TiedAccount.in_force.where(low_account_id: pairs.map(&:first), high_account_id: pairs.map(&:last)).pluck(:low_account_id, :high_account_id).to_set
      end
      private_class_method :tied_pairs
    end
  end
end
