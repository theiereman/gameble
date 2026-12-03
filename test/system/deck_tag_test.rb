require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/decks"

# A trade that takes a deck's last copy of a game leaves the deck incomplete, as the trade picker said; another edition of the game keeps it whole.
class DeckTagTest < ApplicationSystemTestCase
  include SteamSignIn
  include Decks

  setup do
    @player = accounts_players(:player)
    @friend = accounts_players(:moderator)
    low, high = [ @player.id, @friend.id ].minmax
    Game::Friendship.create!(low_player_id: low, high_player_id: high)
    @cards = ranked_cards(@player, 9, titles: Array.new(9) { format("Game %02d", it + 1) })
    @deck = Game::CreateDeck.new.call(player: @player, name: "Vieux briscards").value!
    @cards.first(8).each_with_index { |card, index| Game::SwapDeckCard.new.call(player: @player, token: @deck.token, slot: index + 1, card_season_id: card).value! }
    @taken = @cards.first
    sign_in_browser(@player.steam_id)
  end

  def take_from_player(card_season_id)
    offer = ranked_cards(@friend, 1).sole
    trade = Game::ProposeTrade.new.call(player: @friend, recipient: @player, offer: { offer => 1 }, request: { card_season_id => 1 }).value!
    Game::AcceptTrade.new.call(player: @player, trade_id: trade.id, revision: Game::Trade.find(trade.id).revision).value!
  end

  test "the picker warns of the hole, the trade leaves the deck incomplete and a swap fills it" do
    visit new_trade_path(locale: :en, friend: @friend.token)
    find(".trade-side--own .trade-add").click
    within(".trade-picker") do
      assert_selector ".trade-pick[data-key='#{ref_of(@taken).sub(':', '--s')}'] .deck-holding__names", text: "Leaves a gap in: Vieux briscards"
    end

    take_from_player(@taken)
    visit deck_path(locale: :en, token: @deck.token)
    assert_selector ".deck-formation__count", text: "To complete · 7 / 8"

    spare = (@cards - Game::DeckCard.where(deck_id: @deck.id).pluck(:card_season_id)).first
    find(".deck-queue__place .deck-place[aria-label*='empty']", match: :first).click
    find(".deck-entry__button[data-ref='#{ref_of(spare)}']").click
    assert_selector ".deck-formation__count", text: "Complete · 8 / 8"
  end

  test "another owned edition of the game keeps the deck complete after the trade" do
    other = second_editions([ @taken ]).sole
    rank([ other ])
    hold(@player, other)
    visit new_trade_path(locale: :en, friend: @friend.token)
    find(".trade-side--own .trade-add").click
    within(".trade-picker") do
      key = ref_of(@taken).sub(":", "--s")
      assert_selector ".trade-pick[data-key='#{key}'] .deck-holding__names", text: "In: Vieux briscards"
      assert_no_selector ".trade-pick[data-key='#{key}'] .deck-holding__names", text: "Leaves a gap"
    end

    take_from_player(@taken)
    visit deck_path(locale: :en, token: @deck.token)
    assert_selector ".deck-queue__place", count: 8
    assert_selector ".deck-formation__count", text: "Complete · 8 / 8"
  end
end
