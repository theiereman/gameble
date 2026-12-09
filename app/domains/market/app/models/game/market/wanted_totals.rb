module Game
  module Market
    # What the wanted table's dock shows for the choices on it, from the rules the validation applies:
    # the entrustments the daily cap lets through, the auctions' gross, commission, net and stamps, and what overflows the cap or the sale slots.
    module WantedTotals
      Sums = Data.define(:now, :entrusted, :listed, :listed_gross, :listed_commission, :listed_amount, :stamps, :all_entrust, :over,
        :over_titles, :over_slots) do
        def to_figures = to_h.transform_keys { it.to_s.camelize(:lower) }
      end

      def self.call(lines, picked, cap_left:, sale_room:, basis_points:, titles:)
        entrusting = lines.select { picked[it.ref]&.choice == "entrust" }
        fits = CapFit.copies(entrusting.map { [ it.ref, it.copies ] }, values_of(entrusting), cap_left)
        auctions = lines.select { picked[it.ref]&.choice == "auction" }
        listed = auctions.sum(&:copies)
        Sums.new(now: entrusting.zip(fits).sum { |line, copies| copies * line.value }, entrusted: fits.sum, listed:,
          **auction_sums(auctions, picked, basis_points), all_entrust: all_entrust(lines, cap_left),
          over: entrusting.sum(&:copies) - fits.sum, over_titles: entrusting.zip(fits).select { |line, copies| copies < line.copies }.map { titles.fetch(it.first.ref) },
          over_slots: [ listed - sale_room, 0 ].max)
      end

      def self.values_of(lines) = lines.to_h { [ it.ref, it.value ] }
      private_class_method :values_of

      def self.all_entrust(lines, cap_left)
        fits = CapFit.copies(lines.map { [ it.ref, it.copies ] }, values_of(lines), cap_left)
        lines.zip(fits).sum { |line, copies| copies * line.value }
      end
      private_class_method :all_entrust

      def self.auction_sums(auctions, picked, basis_points)
        priced = auctions.map { |line| [ line, shown_price(picked[line.ref].start) ] }
        { listed_gross: priced.sum { |line, price| price * line.copies },
          listed_commission: priced.sum { |line, price| AuctionMath.commission(price, basis_points) * line.copies },
          listed_amount: priced.sum { |line, price| AuctionMath.received(price, basis_points) * line.copies },
          stamps: auctions.sum { it.stamp * it.copies } }
      end
      private_class_method :auction_sums

      def self.shown_price(typed)
        price = TypedAmount.price(typed)
        price && price <= SalePreview::SAFE_INTEGER ? price : 0
      end
      private_class_method :shown_price
    end
  end
end
