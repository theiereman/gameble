require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/decks"

# The deck editor keeps every change in the page until Save: a card chosen then added from its face, moved or taken out
# from its face; the budget holding Save back; a warning before leaving unsaved.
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

  test "a card chosen in the collection is added from its face, another card only takes the choice, and Save writes it all" do
    open_editor
    assert_selector ".deck-entry__button", count: 10
    assert_selector ".deck-formation__credits", text: %r{\d+ / 85}i

    entry(@cards.fourth).click
    assert_selector ".deck-entry[data-selected] .deck-actions"
    place(1).click
    assert_selector ".deck-queue__place:first-child[data-selected] .deck-actions"
    assert_no_selector ".deck-entry[data-selected]"
    assert_selector ".deck-queue__place:first-child .card__title", text: /Game 01/i

    entry(@cards.fourth).click
    within(selected) { click_on "Add" }
    assert_selector ".deck-formation__status", visible: :all, text: "Game 04 takes place 4, cost 36 of 85"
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

  test "on a phone the chosen card shows its coming place and its actions sit in a dock at the bottom" do
    resize_to(390, 844)
    open_editor

    entry(@cards.fourth).click
    assert_selector ".deck-queue__place:nth-child(4)[data-ghost] .card__title", text: /Game 04/i
    assert_no_selector ".deck-entry .deck-actions"
    within(".deck-dock") do
      assert_text "Game 04 · cost 9 · place 4"
      click_on "Add"
    end
    assert_selector ".deck-queue__place[data-filled]", count: 4
    assert_no_selector ".deck-dock"

    place(4).click
    within(".deck-dock") { find("[aria-label='Move Game 04 forward']").click }
    assert_selector ".deck-queue__place:nth-child(3)[data-selected] .card__title", text: /Game 04/i
    within(".deck-dock") { click_on "Remove" }
    assert_selector ".deck-queue__place[data-filled]", count: 3
    assert_equal @cards.first(3), stored
  end

  test "past the budget Save stands disabled with the reason" do
    Catalog::CardSeason.where(id: @cards.first(7)).update_all(duel_attack: 10, duel_defence: 2)
    store(@cards.first(7))
    open_editor
    assert_selector ".deck-formation__credits", text: %r{84 / 85}i
    assert_no_selector "#deck-save-over"

    entry(@cards[7]).click
    within(selected) { click_on "Add" }
    assert_selector ".deck-formation__credits[data-tone=over]", text: %r{93 / 85}i
    assert_selector "#deck-save-over", text: "Too expensive for the budget of 85."
    assert_button "Save", disabled: true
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
