require_relative "market_auctions"
require_relative "../../app/domains/market/test/support/market_settings"
require_relative "../../app/domains/game/test/support/holdings"

module CardListingScenario
  extend ActiveSupport::Concern

  include MarketAuctions
  include MarketSettings
  include Holdings

  included do
    setup do
      @player = accounts_players(:player)
      @rare = catalog_card_seasons(:rare_card_one)
      @settings = open_market!
      @minimum = @settings.minimum_price_rare
      @stamp = @settings.stamp_rare
      fund(@player, 1_000)
      hold(@player, @rare.id, 1)
    end
  end

  def fund(player, amount)
    fund!(player, amount, settings: @settings)
  end

  def list(card_season_id: @rare.id, starting_price: @minimum, duration_hours: 24, token: @settings.token, player: @player)
    Game::Market::ListCard.new.call(player:, card_season_id:, starting_price:, duration_hours:, settings_token: token)
  end
end
