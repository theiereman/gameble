module Game
  # Everything the core asks of the market. The core names no market class: the market registers the object that answers
  # (`provider`) when the application boots, so the market depends on the core and never the other way round.
  module MarketPort
    QUESTIONS = %i[current_settings available open_listing_copies bell_notices export_of sale_prices achievement_metrics tied_accounts picoin_movements sale_revenue
      entrusted_copies listings_opened].freeze

    class << self
      attr_writer :provider

      QUESTIONS.each do |question|
        define_method(question) { |*arguments, **options| provider.public_send(question, *arguments, **options) }
      end

      private

      def provider = @provider || raise("No market answers the game: register one in Game::MarketPort.provider")
    end
  end
end
