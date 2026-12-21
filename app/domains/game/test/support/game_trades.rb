require_relative "friendships"
require_relative "holdings"

# Trades: concluded through the real operations (the two players become
# friends if they are not, each is given the copies their side gives, the
# proposer proposes and the recipient accepts), or written and read straight.
module GameTrades
  include Friendships
  include Holdings

  def conclude_trade(proposer, recipient, offer:, request:)
    make_friends(proposer, recipient) unless Game::FriendshipBetween.call(proposer, recipient)
    { proposer => offer, recipient => request }.each do |player, cards|
      cards.each { |card_season_id, quantity| give_copies(player, card_season_id, quantity) }
    end
    trade = Game::ProposeTrade.new.call(player: proposer, recipient:, offer:, request:).value!
    Game::AcceptTrade.new.call(player: recipient, trade_id: trade.id, revision: Game::Trade.find(trade.id).revision).value!
  end

  def trade_item_count = Game::TradeItem.count
  def change_trade_status(trade_id, status) = Game::Trade.where(id: trade_id).update_all(status:)

  def trade!(proposer, recipient, offered:, requested:, closed_at: 1.day.ago, status: "accepted")
    low, high = [ proposer.id, recipient.id ].minmax
    trade = Game::Trade.create!(low_player_id: low, high_player_id: high, proposer_id: proposer.id, recipient_id: recipient.id, status:,
      proposed_at: closed_at - 1.hour, expires_at: closed_at + 6.days, closed_at:)
    Game::TradeItem.create!(trade_id: trade.id, side: "offer", card_season_id: catalog_card_seasons(:common_card_one).id, quantity: offered)
    Game::TradeItem.create!(trade_id: trade.id, side: "request", card_season_id: catalog_card_seasons(:uncommon_card_one).id, quantity: requested)
    trade
  end

  def one_way_trade!(giver, receiver, closed_at: 1.day.ago) = trade!(giver, receiver, offered: 4, requested: 1, closed_at:)

  def create_trade_row!(proposer, recipient, **attributes)
    low, high = [ proposer.id, recipient.id ].minmax
    Game::Trade.create!(low_player_id: low, high_player_id: high, proposer_id: proposer.id, recipient_id: recipient.id, **attributes)
  end

  def latest_trade = Game::Trade.order(:id).last
  def trade_item_rows(trade) = Game::TradeItem.where(trade_id: trade.id).to_a
  def trade_view_count = Game::TradeView.count

  def trade_count = Game::Trade.count

  def sole_trade = Game::Trade.sole

  def trade_revision(trade_id) = Game::Trade.find(trade_id).revision

  def trade_statuses = Game::Trade.order(:id).pluck(:status)

  def message_count = Game::Message.count
  def message_bodies = Game::Message.order(:id).pluck(:body)

  def trade_ids_and_statuses = Game::Trade.order(:id).pluck(:id, :status)
end
