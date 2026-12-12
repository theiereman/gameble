require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/decks"
require_relative "../support/market"
require_relative "../support/trade_picker_index"

# A copy a deck holds, on the screens that count free copies: a deck reserves nothing, so the copy is offered, asked for,
# sold and entrusted like any other, and its owner still sees which decks hold it.
class DeckBlockedCopiesTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include Decks
  include MarketSettings
  include TradePickerIndex

  def sign_in_origin = "/fr"

  setup do
    @player = accounts_players(:player)
    @friend = accounts_players(:moderator)
    @player.update!(persona_name: "Hugo")
    @friend.update!(persona_name: "Lea")
    low, high = [ @player.id, @friend.id ].minmax
    Game::Friendship.create!(low_player_id: low, high_player_id: high)
  end

  def deck(player, name) = new_deck(player, name:)

  def put_in(deck, card_season_id) = add_to_deck(deck, card_season_id)

  def names(decks) = I18n.t("decks.holding.names", locale: :fr, decks:)

  def key_of(card_season_id) = ref_of(card_season_id).sub(":", "--s")

  test "a friend's decked last copy is offered in the picker, with no tag nor deck name, and can be asked for" do
    lone = ranked_cards(@friend, 1, titles: [ "Portal" ]).sole
    put_in(deck(@friend, "Vieux briscards"), lone)
    sign_in(@player)

    get new_trade_path(locale: :fr, friend: @friend.token)

    assert_response :success
    assert_equal [ 1, nil, nil ], picker_card(:friend, key_of(lone)).values_at(:max, :tag, :decks)
    assert_no_match(/Vieux briscards/, response.body)

    assert_difference -> { Game::Trade.count }, 1 do
      post trades_path(locale: :fr), params: { friend: @friend.token, take: { key_of(lone) => "1" } }
    end
  end

  test "the owner's picker names the decks of a decked card, which stays offerable, and has no removal" do
    card = ranked_cards(@player, 1, titles: [ "Portal" ]).sole
    [ deck(@player, "Vieux briscards"), deck(@player, "Nouveaux venus") ].each { put_in(it, card) }
    sign_in(@player)

    get new_trade_path(locale: :fr, friend: @friend.token)

    pick = picker_card(:own, key_of(card))
    assert_equal [ 1, "Dans un deck", names("Vieux briscards, Nouveaux venus") ], [ *pick.values_at(:max, :tag), pick[:decks] ]
    assert_includes pick[:label], I18n.t("decks.holding.words", locale: :fr, decks: "Vieux briscards, Nouveaux venus")
    assert_select "template[data-trade-board-picker-target='pickTemplate'] .trade-pick__foot .deck-holding .deck-holding__names"
    assert_select "dialog[id^=deck-removal], .deck-holding button", false
  end

  test "the owner's picker warns of the hole a deck would be left with, unless another edition of the game is held" do
    cards = ranked_cards(@player, 8)
    cards.each { put_in(@deck ||= deck(@player, "Vieux briscards"), it) }
    other = second_editions([ cards.second ]).sole
    rank([ other ])
    hold(@player, other)
    sign_in(@player)

    get new_trade_path(locale: :fr, friend: @friend.token)

    hole = I18n.t("decks.holding.hole", locale: :fr, decks: "Vieux briscards")
    assert_includes picker_card(:own, key_of(cards.first))[:decks], hole
    assert_equal names("Vieux briscards"), picker_card(:own, key_of(cards.second))[:decks]
  end

  test "on a trade the friend proposed, the player's counter board names the decks of their decked card" do
    card = ranked_cards(@player, 1, quantity: 2, titles: [ "Portal" ]).sole
    put_in(deck(@player, "Vieux briscards"), card)
    trade = Game::ProposeTrade.new.call(player: @friend, recipient: @player, offer: {}, request: { card => 1 }).value!
    sign_in(@player)

    get counter_trade_path(locale: :fr, token: trade.token)

    assert_response :success
    pick = picker_card(:own, key_of(card))
    assert_equal [ 2, "Dans un deck", names("Vieux briscards") ], [ *pick.values_at(:max, :tag), pick[:decks] ]
  end

  test "the entrust grid offers a decked edition and names its decks" do
    open_market!
    card, free = ranked_cards(@player, 2, titles: [ "Portal", "Hades" ])
    put_in(deck(@player, "Vieux briscards"), card)
    sign_in(@player)

    get new_market_entrustment_path(locale: :fr, filter: { query: "" })

    assert_select ".entrust-cell[data-ref='#{ref_of(card)}'] .deck-holding__names", /Vieux briscards/
    assert_select ".entrust-cell[data-ref='#{ref_of(free)}']"
    assert_select ".entrust-cell[data-ref='#{ref_of(free)}'] .deck-holding__names", false
  end

  test "the sale grid shows a decked Rare as free to choose, with its decks named and no removal" do
    open_market!
    card = ranked_cards(@player, 1, titles: [ "Portal" ]).sole
    Catalog::CardSeason.where(id: card).update_all(rarity: :rare)
    put_in(deck(@player, "Vieux briscards"), card)
    sign_in(@player)

    get new_market_sale_path(locale: :fr)

    assert_select ".sale-cell[data-ref='#{ref_of(card)}'][aria-disabled]", false
    assert_select ".sale-cell[data-ref='#{ref_of(card)}']" do
      assert_select ".sale-cell__decks", names("Vieux briscards")
      assert_select "button", 0
    end
    assert_select "#sale-decked, dialog[id^=deck-removal]", false
  end
end
