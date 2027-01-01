require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/decks"

# The season decks: listed on the Duels screen, built in the pool editor, and played in practice.
class ArenaDecksControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include Decks

  setup do
    @lea = accounts_players(:player)
    @deck = arena_deck_of(@lea, appids: pool_appids(15))
    @spare = arena_editions(pool_appids(17)).values.last(2)
    hold_all(@lea, [ @spare.first ])
    sign_in(@lea)
  end

  def card_ids = @deck.card_ids

  def spare_card = card_of(@spare.first)

  def slugs(card_ids) = Catalog::CardFaces.call(card_ids, locale: :en).values_at(*card_ids).map(&:slug)

  # Cost, attack and life of each game of the deck, by slug.
  def pool_stats
    games = Game::ArenaPool.games(pool_appids(15)).map { [ it.cost, it.attack, it.defence ] }
    slugs(arena_editions(pool_appids(15)).values.map { card_of(it) }).zip(games).to_h
  end

  def unowned_card = card_of(@spare.last)

  test "the Duels screen lists the season decks and practises with them" do
    get duels_path(locale: :en)

    assert_select ".season-deck[href=?]", edit_arena_deck_path(token: @deck.token, locale: :en), text: /Season deck/
    assert_select ".season-deck[href] .season-deck__cover", 15
    assert_equal %w[Assault Conquest Shelter], css_select("[aria-labelledby=season-loadouts-heading] .season-deck--default .season-deck__name").map(&:text)
    assert_select "[aria-labelledby=season-decks-heading]" do
      assert_select ".duel-window__note", text: "1 / 5"
      assert_select ".season-deck", 1
    end
    assert_select ".season-deck--default a", 0
    assert_select ".season-deck__missing", 0
    assert_select "#season-tutorial .duel-tutorial__step", 6
    assert_select ".duel-tutorial__opener[data-bottom-sheet-opens=season-tutorial]"
    assert_select "#season-tutorial" do
      assert_select "[data-tutorial-offered-value=true]", 0
    end
    assert_select "#guided-duel-offer form[action=?]", duel_guide_path(locale: :en)
    assert_html_fixture("guided_duel_offer", ".duel-guide")
    assert_select ".season-decks a[href=?]", new_arena_deck_path(locale: :en)
    assert_select "form[action=?] input[type=radio][name=deck_token][value=?][checked]", duel_practice_path(locale: :en), @deck.token
    assert_select "a.duel-decks-link[href=?]", arena_decks_path(locale: :en)

    post duel_practice_path(locale: :en), params: { deck_token: @deck.token }

    assert_redirected_to %r{/en/duels/\w{24}\z}
  end

  test "the editor shows the whole pool in the catalog, owned games to pick and the others locked" do
    get edit_arena_deck_path(token: @deck.token, locale: :en)

    assert_response :success
    assert_select "[style]", 0
    assert_select "input[name='cards[]']", 17
    assert_select "input[name='cards[]'][checked]", 15
    assert_select ".arena-pick--locked input[disabled][value=?]", slugs([ unowned_card ]).sole
    assert_equal slugs(card_ids).sort, css_select(".arena-deck__pick[data-slug]:not([hidden])").pluck("data-slug").sort
    assert_equal pool_stats, css_select(".arena-deck__pick[data-slug]:not([hidden])").to_h { |pick| [ pick["data-slug"], pick.css(".arena-deck__stat").map { it.text.to_i } ] }
    assert_select ".arena-deck__pick[data-slug][hidden]", 1
    assert_select ".arena-deck__pick--empty:not([hidden])", 0
    assert_html_fixture("arena_deck_editor", "section.arena-deck")
  end

  test "saving a deck swaps a game and goes back to the Duels screen" do
    picked = card_ids.drop(1) + [ spare_card ]

    patch arena_deck_path(token: @deck.token, locale: :en), params: { name: "Swapped", cards: slugs(picked) }

    assert_redirected_to duels_path(locale: :en)
    assert_equal [ "Swapped", picked ], Game::SeasonDecks.listing(@lea).map { [ it.name, it.card_ids ] }.sole
  end

  test "a game the player does not own is refused and the editor comes back with the reason and the picks" do
    post arena_decks_path(locale: :en), params: { name: "Greedy", cards: slugs([ unowned_card ]) }

    assert_response :unprocessable_content
    assert_select ".arena-deck__refusal", Game::SaveArenaDeck.failure_message(:card_not_owned)
    assert_select "input[name=name][value=Greedy]"
    assert_equal 1, Game::SeasonDecks.listing(@lea).size
  end

  test "a new deck starts empty and a deleted one leaves the list" do
    get new_arena_deck_path(locale: :en)
    assert_select "input[name='cards[]'][checked]", 0
    assert_select ".arena-deck__pick--empty:not([hidden])", 15

    delete arena_deck_path(token: @deck.token, locale: :en)

    assert_redirected_to duels_path(locale: :en)
    assert_empty Game::SeasonDecks.listing(@lea)
  end

  test "another player's deck is not found" do
    sign_in(accounts_players(:moderator))

    get edit_arena_deck_path(token: @deck.token, locale: :en)

    assert_response :not_found
  end
end
