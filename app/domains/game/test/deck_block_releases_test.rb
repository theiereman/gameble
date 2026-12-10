require "test_helper"
require "support/decks"
require "support/deck_block_scenario"

# A deck reserves nothing: a trade or a listing reserves and releases its own copies, and the deck keeps its card
# whether the trade is declined, cancelled, expired or dropped as its proposer goes private.
class Game::DeckBlockReleasesTest < ActiveSupport::TestCase
  include Decks
  include DeckBlockScenario

  def propose = Game::ProposeTrade.new.call(player: @player, recipient: @friend, offer: { @card => 1 }, request: { @wanted => 1 }).value!
  def revision(trade) = Game::Trade.find(trade.id).revision

  test "a trade may offer every copy, the decked one too" do
    assert Game::ProposeTrade.new.call(player: @player, recipient: @friend, offer: { @card => 2 }, request: { @wanted => 1 }).success?

    assert_equal 2, reserved_copies_of(@player, @card)
  end

  test "a friend may ask for every copy, the decked one too" do
    ask = ->(copies) { Game::ProposeTrade.new.call(player: @friend, recipient: @player, offer: { @wanted => 1 }, request: { @card => copies }) }

    assert_equal :request_exceeds_holdings, ask.(3).failure
    assert ask.(2).success?
  end

  test "a decked last copy is asked for" do
    Game::Holding.where(player_id: @player.id, card_season_id: @card).update_all(quantity: 1)

    assert Game::ProposeTrade.new.call(player: @friend, recipient: @player, offer: { @wanted => 1 }, request: { @card => 1 }).success?
  end

  test "the asker's own deck of the edition takes nothing from what they may ask for" do
    hold(@friend, @card)
    their_deck = Game::CreateDeck.new.call(player: @friend).value!
    Game::AddCardToDeck.new.call(player: @friend, token: their_deck.token, card_season_id: @card).value!

    assert Game::ProposeTrade.new.call(player: @friend, recipient: @player, offer: {}, request: { @card => 1 }).success?
  end

  test "a declined trade frees only its copy" do
    trade = propose
    assert Game::DeclineTrade.new.call(player: @friend, trade_id: trade.id, revision: revision(trade)).success?

    assert_deck_block_kept
  end

  test "a cancelled trade frees only its copy" do
    trade = propose
    assert Game::CancelTrade.new.call(player: @player, trade_id: trade.id).success?

    assert_deck_block_kept
  end

  test "an expired trade frees only its copy" do
    trade = propose
    travel 8.days do
      assert Game::ExpireTrade.new.call(player: @player, trade_id: trade.id).success?
    end

    assert_deck_block_kept
  end

  test "going private drops the open trades and keeps the deck block" do
    trade = propose
    assert Accounts::SetVisibility.new.call(player: @player, visibility: "private").success?

    assert_equal "cancelled", Game::Trade.find(trade.id).status
    assert_deck_block_kept
  end
end
