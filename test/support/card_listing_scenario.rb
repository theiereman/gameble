module CardListingScenario
  extend ActiveSupport::Concern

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
    Game::Market::Ledger.post(Game::Market::Mint.credit(player_id: player.id, amount:, settings_id: @settings.id))
  end

  def list(card_season_id: @rare.id, starting_price: @minimum, duration_hours: 24, token: @settings.token, player: @player)
    Game::Market::ListCard.new.call(player:, card_season_id:, starting_price:, duration_hours:, settings_token: token)
  end
end
