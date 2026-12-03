require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/decks"

# The deck editor keeps every change in the page until Save: a card chosen then added from its face, moved or taken out
# from its face, dragged in, reordered and dragged out; the budget holding Save back; a warning before leaving unsaved.
class DeckEditorTest < ApplicationSystemTestCase
  include SteamSignIn
  include Decks

  setup do
    @player = accounts_players(:player)
    @cards = ranked_cards(@player, 10, titles: Array.new(10) { format("Game %02d", it + 1) })
    @deck = Game::CreateDeck.new.call(player: @player, name: "Vieux").value!
    store(@cards.first(3))
    sign_in_browser(@player.steam_id)
  end

  def store(cards, deck: @deck) = Game::SaveDeck.new.call(player: @player, token: deck.token, name: deck.name, places: cards + [ nil ] * (8 - cards.size)).value!

  def open_editor(deck = @deck, locale: :en) = visit(deck_path(locale:, token: deck.token))

  def place(position) = find(".deck-queue__place:nth-child(#{position}) .deck-place")

  def entry(card_season_id) = find(".deck-entry__button[data-ref='#{ref_of(card_season_id)}']")

  def stored = Game::DeckCard.where(deck_id: @deck.id).order(:slot).pluck(:card_season_id)

  def drafted = all("form.deck-save input[name='places[]']", visible: :all).map(&:value).compact_blank

  def selected = find("[data-selected]")

  def drag(from, to)
    page.driver.browser.action.move_to(from.native).click_and_hold.move_by(12, 12).pause(duration: 0.1)
      .move_to(to.native).pause(duration: 0.3).move_by(2, 2).pause(duration: 0.3).release.perform
  end

  test "a card chosen in the collection is added from its face, another card only takes the choice, and Save writes it all" do
    open_editor
    assert_selector ".deck-entry__button", count: 10
    assert_selector ".deck-formation__credits", text: %r{24 / 90}i

    entry(@cards.fourth).click
    assert_selector ".deck-entry[data-selected] .deck-actions"
    place(1).click
    assert_selector ".deck-queue__place:first-child[data-selected] .deck-actions"
    assert_no_selector ".deck-entry[data-selected]"
    assert_selector ".deck-queue__place:first-child .card__title", text: /Game 01/i

    entry(@cards.fourth).click
    within(selected) { click_on "Add" }
    assert_selector ".deck-formation__status", visible: :all, text: "Game 04 takes place 4, cost 32 of 90"
    assert_selector ".deck-queue__place:nth-child(4) .card__title", text: /Game 04/i
    assert_no_selector "[data-selected]"
    assert_equal @cards.first(3), stored

    click_on "Save"
    assert_current_path duels_path(locale: :en)
    assert_equal @cards.first(4), stored
  end

  test "the chosen place's card moves and leaves from its face, and Escape or a click elsewhere drops the choice" do
    open_editor

    place(2).click
    find("[aria-label='Move Game 02 forward']").click
    assert_selector ".deck-formation__status", visible: :all, text: "Game 02 moves to place 1"
    assert_selector ".deck-queue__place:first-child .card__title", text: /Game 02/i
    assert_selector "[aria-label='Move Game 02 forward'][aria-disabled=true]"
    find("[aria-label='Move Game 02 back']").send_keys(:enter)
    assert_selector ".deck-queue__place:nth-child(2) .card__title", text: /Game 02/i

    page.send_keys(:escape)
    assert_no_selector "[data-selected]"

    place(3).click
    within(selected) { click_on "Remove" }
    assert_selector ".deck-queue__place[data-filled]", count: 2
    assert_equal [ ref_of(@cards.first), ref_of(@cards.second) ], drafted

    place(1).click
    find("#deck-sheet-heading").click
    assert_no_selector "[data-selected]"
    assert_equal @cards.first(3), stored
  end

  test "a collection card dragged in takes its place among the others, the line-up reorders, and a card dragged out leaves" do
    open_editor

    drag(entry(@cards.fourth), place(2))
    assert_selector ".deck-queue__place[data-filled]", count: 4
    assert_includes [ 1, 2 ], drafted.index(ref_of(@cards.fourth))

    drag(place(1), place(3))
    assert_selector ".deck-formation__status", visible: :all, text: /Game 01 moves to place [23]/

    drag(place(1), entry(@cards[6]))
    assert_selector ".deck-queue__place[data-filled]", count: 3
    assert_equal @cards.first(3), stored
  end

  test "a full line-up refuses a dropped card, and past the budget Save stands disabled with the reason" do
    Catalog::CardSeason.where(id: @cards.first(7)).update_all(duel_attack: 10, duel_defence: 2)
    store(@cards.first(7))
    open_editor
    assert_selector ".deck-formation__credits", text: %r{84 / 90}i
    assert_no_selector "#deck-save-over"

    entry(@cards[7]).click
    within(selected) { click_on "Add" }
    assert_selector ".deck-formation__credits[data-tone=over]", text: %r{92 / 90}i
    assert_selector "#deck-save-over", text: "Too expensive for the budget of 90."
    assert_button "Save", disabled: true

    drag(entry(@cards[8]), place(2))
    assert_selector ".deck-queue__place[data-filled]", count: 8
    assert_not_includes drafted, ref_of(@cards[8])
  end

  test "leaving with unsaved changes asks first; Cancel throws them away without asking" do
    open_editor
    fill_in "Deck name", with: "Brouillon"
    assert_selector ".deck-sheet__name", text: /Brouillon/i

    dismiss_confirm("Leave without saving? Your changes will be lost.") { execute_script("Turbo.visit('#{duels_path(locale: :en)}')") }
    assert_current_path deck_path(locale: :en, token: @deck.token)

    click_on "Cancel"
    assert_current_path duels_path(locale: :en)
    assert_equal "Vieux", @deck.reload.name
  end

  test "a game deck says it was made by the game until a change is saved" do
    Game::Deck.where(player_id: @player.id).delete_all
    ranked_cards(@player, 8)
    Game::CreateGameDecks.new.call(player: @player).value!
    deck = Game::Deck.where(player_id: @player.id).order(:id).first
    open_editor(deck, locale: :fr)
    assert_text "Créé par le jeu"

    place(2).click
    find("[aria-label^='Avancer']").click
    click_on "Enregistrer"

    assert_current_path duels_path(locale: :fr)
    assert_selector ".deck-row", count: 3
    assert_selector ".deck-row", text: "CRÉÉ PAR LE JEU", count: 2
    assert_not_nil deck.reload.edited_at
  end
end
