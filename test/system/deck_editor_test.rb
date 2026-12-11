require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/decks"

# The deck editor keeps every change in the page until Save: a card added to an empty place, swapped in by a drag, two
# taps or the keyboard, or taken out above eight cards; the budget refusing what passes it, in words; a warning before
# leaving unsaved.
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

  def open_editor(deck = @deck, locale: :en) = visit(deck_path(locale:, token: deck.token))

  def place_of(card_season_id) = find(".deck-place[data-ref='#{ref_of(card_season_id)}']")

  def status = find(".deck-formation__status")

  # A pointer drag in steps: the fallback drag starts after the pointer has moved a few pixels.
  def drag(source, target)
    page.driver.browser.action.click_and_hold(source.native).move_by(12, 12).move_to(target.native).move_by(1, 1).release.perform
  end

  def entry(card_season_id) = find(".deck-entry__button[data-ref='#{ref_of(card_season_id)}']")

  def stored = Game::DeckCard.where(deck_id: @deck.id).order(:slot).pluck(:card_season_id)

  def drafted = all("form.deck-save input[name='places[]']", visible: :all).map(&:value).compact_blank

  def selected = find("[data-selected]")

  test "a card chosen in the collection joins the deck from its face, and Save writes it" do
    open_editor
    assert_selector ".deck-entry__button", count: 10
    assert_selector ".deck-places__place", count: 12
    assert_selector ".deck-formation__credits", text: %r{cost 27 / 85}i

    entry(@cards.fourth).click
    assert_selector ".deck-entry[data-selected] .deck-actions"
    within(selected) { click_on "Add" }
    assert_selector ".deck-formation__status", text: "Game 04 joins the deck, cost 36 of 85"
    assert_selector ".deck-places__place[data-filled]", count: 4
    assert_selector ".deck-formation__credits", text: %r{cost 36 / 85}i
    assert_no_selector "[data-selected]"
    assert_equal @cards.first(3), stored

    click_on "Save"
    assert_current_path duels_path(locale: :en)
    assert_equal @cards.first(4), stored.sort
  end

  test "offering a card writes under the places without pushing the collection down" do
    open_editor
    assert_selector ".deck-entry__button", count: 10
    top = -> { evaluate_script("document.querySelector('.deck-collection').getBoundingClientRect().top + scrollY") }
    before = top.call

    entry(@cards.first).hover
    assert_selector ".deck-place__outcome", text: /already/i, minimum: 1

    assert_equal before, top.call
  end

  test "no place is numbered or marked and nothing moves a card among the others" do
    open_editor
    place_of(@cards.first).click

    assert_no_selector "[data-deck-move]"
    assert_no_text "FRONT"
    assert_no_button "Move Game 01 forward"
    assert_no_selector ".deck-place__number"
    assert_selector ".deck-places__place[data-empty=required]", count: 8
    assert_selector ".deck-places__place[data-empty=optional]", count: 4
    assert_selector ".deck-place[aria-label='Empty place, to complete']", count: 5
    assert_selector ".deck-place[aria-label='Empty place, optional']", count: 4
    assert_selector ".deck-place[aria-label='Game 01, cost 9']"
  end

  test "a ninth card is added and taken out again, RETIRER showing only above eight cards" do
    store(@cards.first(8))
    open_editor

    place_of(@cards.first).click
    assert_selector "[data-selected]"
    assert_no_selector ".deck-actions"
    entry(@cards[8]).click
    assert_selector ".deck-formation__status", text: "Game 09 replaces Game 01, cost 72 of 85"
    assert_selector ".deck-places__place[data-filled]", count: 8

    entry(@cards[9]).click
    within(selected) { click_on "Add" }
    assert_selector ".deck-places__place[data-filled]", count: 9
    assert_selector ".deck-formation__credits", text: %r{cost 81 / 85}i
    assert_selector ".deck-place[aria-label='Empty place, optional']", count: 3

    place_of(@cards[9]).click
    within(selected) { click_on "Remove" }
    assert_selector ".deck-formation__status", text: "Game 10 leaves the deck, cost 72 of 85"
    assert_selector ".deck-places__place[data-filled]", count: 8
    place_of(@cards[1]).click
    assert_no_selector ".deck-actions"
  end

  test "a card is swapped by two taps, in either order, and by the keyboard, on a desktop and on a phone" do
    store(@cards.first(8))
    [ [ 1280, 900 ], [ 390, 844 ] ].each do |width, height|
      resize_to(width, height)
      open_editor

      place_of(@cards[0]).click
      entry(@cards[8]).click
      assert_selector ".deck-formation__status", text: "Game 09 replaces Game 01, cost 72 of 85"
      assert_equal [ ref_of(@cards[8]) ], drafted - @cards.first(8).map { ref_of(it) }
      assert_no_selector ".deck-place[data-ref='#{ref_of(@cards[0])}']"

      entry(@cards[9]).click
      place_of(@cards[1]).click
      assert_selector ".deck-formation__status", text: "Game 10 replaces Game 02, cost 72 of 85"

      open_editor
      place_of(@cards[2]).send_keys(:enter)
      entry(@cards[8]).send_keys(:enter)
      assert_selector ".deck-formation__status", text: "Game 09 replaces Game 03, cost 72 of 85"
      assert_no_selector ".deck-place[data-ref='#{ref_of(@cards[2])}']"
    end
  ensure
    resize_to(1280, 900)
  end

  test "a card is swapped in by a drag onto a deck card and joins by a drag onto an empty place" do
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
    end
  ensure
    resize_to(1280, 900)
  end

  test "a card past the budget or of a game already in the deck is refused with the reason in words" do
    Catalog::CardSeason.where(id: @cards.first(7)).update_all(duel_attack: 10, duel_defence: 2)
    Catalog::CardSeason.where(id: @cards[7]).update_all(duel_attack: 10, duel_defence: 5)
    twin = second_editions([ @cards[1] ]).sole
    hold(@player, twin)
    rank([ twin ])
    store(@cards.first(7))
    open_editor
    assert_selector ".deck-formation__credits", text: %r{cost 84 / 85}i

    entry(@cards[7]).click
    assert_selector ".deck-entry[data-refusal=too_expensive] .deck-entry__stamp", text: /too expensive/i
    assert_selector ".deck-places__place:not([data-filled]) .deck-place__outcome", text: /too expensive/i, minimum: 1
    within(selected) { assert_selector "button[aria-disabled=true]" }
    find(".deck-places__place:not([data-filled]) .deck-place", match: :first).click
    assert_selector ".deck-formation__status", text: "Too expensive"
    assert_selector ".deck-places__place[data-filled]", count: 7

    page.send_keys(:escape)
    assert_no_selector "[data-selected]"
    place_of(@cards[0]).click
    assert_selector ".deck-entry[data-refusal=too_expensive]", text: /too expensive/i
    entry(@cards[7]).click
    assert_selector ".deck-formation__status", text: "Too expensive"
    assert_no_selector ".deck-place[data-ref='#{ref_of(@cards[7])}']"

    place_of(@cards[1]).click
    entry(twin).click
    assert_selector ".deck-formation__status", text: "Game 02 replaces Game 02, cost 81 of 85"
    assert_no_selector ".deck-place[data-ref='#{ref_of(@cards[1])}']"
    place_of(@cards[3]).click
    entry(@cards[1]).click
    assert_selector ".deck-formation__status", text: "Already in the deck"
  end

  test "the line under the deck follows each change in what the first turn's budget lets it do" do
    store(@cards.first(8))
    Catalog::CardSeason.where(id: @cards[8]).update_all(duel_attack: 10, duel_defence: 5)
    open_editor
    assert_selector ".deck-formation__turn", text: "Turn 1 · budget 20 · 28 pairs of 28 can be placed together · no trio"

    place_of(@cards[0]).click
    entry(@cards[8]).click
    assert_selector ".deck-formation__turn",
      text: "Turn 1 · budget 20 · 21 pairs of 28 can be placed together · no trio · 1 card can only be placed alone"
    assert_selector ".deck-formation__count", text: "8 cards · 8 to 12"
  end

  test "the budget filter follows the deck, and the added card keeps the focus through the reload" do
    store(@cards.first(7))
    give_duel_values(@cards[7..8], attack: 9, defence: 5)
    open_editor
    find(".filter-chip", text: /fits the budget/i).click
    assert_selector "#collection-results[complete]"

    entry(@cards[9]).click
    within(selected) { click_on "Add" }
    assert_selector "#collection-results-status", text: "8 cards", visible: :all
    assert_selector ".deck-entry__button[data-ref='#{ref_of(@cards[9])}']:focus"
    assert_equal @cards.first(7), stored
  end

  test "a value range thumb narrows the list, stops at the other one, and Clear all puts both back" do
    give_duel_values(@cards[8..9], attack: 9, defence: 3)
    open_editor
    find(".filter-chip", text: /values/i).click
    low = find("input[aria-label='Attack, minimum']")

    low.send_keys(:arrow_right, :arrow_right, :arrow_right, :arrow_right, :arrow_right)
    assert_selector ".range-slider__value", text: "6 – 10"
    assert_selector "#collection-results-status", text: "2 cards", visible: :all

    find("input[aria-label='Attack, maximum']").send_keys(:home)
    assert_selector ".range-slider__value", text: "6 – 6"
    page.send_keys(:escape)
    find(".filters__clear").click
    assert_selector "#collection-results-status", text: "10 cards", visible: :all
    assert_equal %w[1 10], all("input[name$=_attack]", visible: :all).map(&:value)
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

  test "a game deck says it was made by the game until a change is saved" do
    Game::Deck.where(player_id: @player.id).delete_all
    cards = ranked_cards(@player, 9)
    Game::CreateGameDecks.new.call(player: @player).value!
    deck = Game::Deck.where(player_id: @player.id).order(:id).first
    open_editor(deck, locale: :fr)
    assert_text "Créé par le jeu"

    spare = all(".deck-entry__button").map { it["data-ref"] }.find { !drafted.include?(it) }
    first_place = find(".deck-places__place[data-filled] .deck-place", match: :first)
    first_place.click
    find(".deck-entry__button[data-ref='#{spare}']").click
    assert_selector ".deck-formation__status", text: /remplace/
    click_on "Enregistrer"

    assert_current_path duels_path(locale: :fr)
    assert_selector ".deck-row", count: 3
    assert_selector ".deck-row", text: "CRÉÉ PAR LE JEU", count: 2
    assert_not_nil deck.reload.edited_at
  end
end
