require_relative "shooting_duels"
require_relative "live_duels"
require_relative "../../app/domains/game/test/support/holdings"

module TradeDuelScenario
  extend ActiveSupport::Concern

  include ShootingDuels
  include LiveDuels
  include Holdings

  included do
    setup do
      travel_to Time.zone.now.change(usec: 0)
      @lea = accounts_players(:player)
      @hugo = accounts_players(:moderator)
      shooting_deck(@lea, values: Array.new(8) { |index| [ index + 3, 2 ] })
      shooting_deck(@hugo)
      befriend_online(@lea, @hugo)
      @mine = catalog_card_seasons(:portal_one).id
      @theirs = catalog_card_seasons(:rare_card_one).id
      @lea_holding = hold(@lea, @mine, 3)
      @hugo_holding = hold(@hugo, @theirs, 2)
      @trade = propose
    end
  end

  def propose = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { @theirs => 1 }, request: { @mine => 2 }).value!
  def challenge_from_trade(trade = @trade, player: @lea, days: 1) = Game::ChallengeFromTrade.new.call(player:, trade_id: trade.id, days:)
end
