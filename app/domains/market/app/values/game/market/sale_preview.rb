module Game
  module Market
    # The figures a seller sees under a typed starting price, from the same AuctionMath the listing and its settlement run:
    # the commission and the amount received, the price the auction opens at over the orders it would convert, and the orders left under it.
    module SalePreview
      SAFE_INTEGER = (2**53) - 1

      Figures = Data.define(:commission, :received, :opening, :left)

      EMPTY = Figures.new(commission: nil, received: nil, opening: nil, left: [])

      def self.call(starting_price:, settings:, order_prices: [])
        return EMPTY unless starting_price&.positive?

        orders = order_prices.sort.reverse
        reaching, left = orders.partition { it >= starting_price }
        readable = starting_price <= SAFE_INTEGER
        Figures.new(commission: (AuctionMath.commission(starting_price, settings.commission_basis_points) if readable),
          received: (AuctionMath.received(starting_price, settings.commission_basis_points) if readable),
          opening: (opening(reaching, starting_price, settings) unless reaching.empty?), left:)
      end

      # The start an untouched form carries: the lowest order's price raised to the edition's minimum, which turns every order into a bid.
      def self.prefilled_start(order_prices, minimum) = ([ order_prices.min, minimum ].max if order_prices.any?)

      def self.opening(reaching, starting_price, settings)
        AuctionMath.displayed_price(highest: reaching.first, second: reaching.second, starting_price:, basis_points: settings.increment_basis_points)
      end
      private_class_method :opening
    end
  end
end
