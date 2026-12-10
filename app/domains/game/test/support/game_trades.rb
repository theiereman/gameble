require_relative "friendships"
require_relative "holdings"

# Concludes a trade through the real operations: the two players become
# friends if they are not, each is given the copies their side gives, the
# proposer proposes and the recipient accepts.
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
end
