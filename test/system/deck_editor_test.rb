require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/decks"

# What only a real browser can tell of the deck editor: real pointer drags, and the warning before a Turbo visit leaves
# unsaved changes.
class DeckEditorTest < ApplicationSystemTestCase
  include SteamSignIn
  include Decks

  setup do
    @player = accounts_players(:player)
    @cards = ranked_cards(@player, 10, titles: Array.new(10) { format("Game %02d", it + 1) })
    @deck = new_deck(@player, name: "Vieux")
    store(@cards.first(3))
    sign_in_browser(@player.steam_id)
  end

  def store(cards, deck: @deck) = Game::SaveDeck.new.call(player: @player, token: deck.token, name: deck.name, places: cards + [ nil ] * (Game::DeckLimits.places - cards.size)).value!

  def open_editor = visit(deck_path(locale: :en, token: @deck.token))

  def place_of(card_season_id) = find(".deck-place[data-ref='#{ref_of(card_season_id)}']")

  # A pointer drag in steps: the fallback drag starts after the pointer has moved a few pixels.
  def drag(source, target)
    page.driver.browser.action.click_and_hold(source.native).move_by(12, 12).move_to(target.native).move_by(1, 1).release.perform
  end

  def entry(card_season_id) = find(".deck-entry__button[data-ref='#{ref_of(card_season_id)}']")

  test "real drags swap a card in, join one to an empty place and take one out, on a desktop and on a phone" do
    store(@cards.first(8))
    [ [ 1280, 900 ], [ 390, 844 ] ].each do |width, height|
      resize_to(width, height)
      open_editor

      drag(entry(@cards[8]), place_of(@cards[0]))
      assert_selector ".deck-formation__status", text: "Game 09 replaces Game 01, cost 72 of 85"
      assert_no_selector ".deck-place[data-ref='#{ref_of(@cards[0])}']"

      drag(entry(@cards[9]), find(".deck-places__place[data-empty=optional]:not([data-filled])", match: :first))
      assert_selector ".deck-formation__status", text: "Game 10 joins the deck, cost 81 of 85"
      assert_selector ".deck-places__place[data-filled]", count: 9

      drag(place_of(@cards[1]), entry(@cards[0]))
      assert_selector ".deck-formation__status", text: "Game 02 leaves the deck"
      assert_selector ".deck-places__place[data-filled]", count: 8
    end
  end

  test "leaving with unsaved changes asks first, and leaving anyway keeps the deck as it was" do
    open_editor
    fill_in "Deck name", with: "Brouillon"
    assert_selector ".deck-sheet__name", text: /Brouillon/i

    execute_script("Turbo.visit('#{duels_path(locale: :en)}')")
    within("#confirm-dialog", text: "Leave without saving? Your changes will be lost.") { click_on "Cancel" }
    assert_current_path deck_path(locale: :en, token: @deck.token)

    execute_script("Turbo.visit('#{duels_path(locale: :en)}')")
    within("#confirm-dialog", text: "Leave without saving? Your changes will be lost.") { click_on "Confirm" }
    assert_current_path duels_path(locale: :en)
    assert_equal "Vieux", @deck.reload.name
  end
end
