require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/decks"

# The deck editor: a card swapped in by two taps, by drag and by keyboard, a move by drag and by the bar, a swap past the
# budget refused, undo sending the inverse change, and a game deck losing its tag on its first change.
class DeckEditorTest < ApplicationSystemTestCase
  include SteamSignIn
  include Decks

  setup do
    @player = accounts_players(:player)
    @cards = ranked_cards(@player, 10, titles: Array.new(10) { format("Game %02d", it + 1) })
    @deck = Game::CreateDeck.new.call(player: @player).value!
    @cards.first(3).each_with_index { |card, index| Game::SwapDeckCard.new.call(player: @player, token: @deck.token, slot: index + 1, card_season_id: card).value! }
    sign_in_browser(@player.steam_id)
  end

  def open_editor(deck = @deck, locale: :en) = visit(deck_path(locale:, token: deck.token))

  def place(position) = find(".deck-queue__place:nth-child(#{position}) .deck-place")

  def entry(card_season_id) = find(".deck-entry__button[data-ref='#{ref_of(card_season_id)}']")

  def stored = Game::DeckCard.where(deck_id: @deck.id).order(:slot).pluck(:slot, :card_season_id)

  def drag(from, to)
    page.driver.browser.action.move_to(from.native).click_and_hold.move_by(12, 12).move_to(to.native).release.perform
  end

  test "two taps swap a card, the status line says so and undo sends the inverse change" do
    open_editor
    assert_selector ".deck-entry__button", count: 10
    assert_selector ".deck-credits__figure", text: "24 / 90"

    place(1).click
    assert_selector ".deck-place[aria-pressed=true]", count: 1
    assert_no_selector ".deck-entry__button[data-ref='#{ref_of(@cards.second)}']"
    entry(@cards.fourth).click

    assert_selector ".deck-formation__status", visible: :all, text: "Game 04 replaces Game 01, cost 24 of 90"
    assert_selector ".deck-queue__place:first-child .card__title", text: /Game 04/i
    eventually("the swap should be saved") { stored.first == [ 1, @cards.fourth ] }

    find("button[aria-label='Undo the last change']").click
    assert_selector ".deck-formation__status", visible: :all, text: "Change undone."
    assert_selector ".deck-queue__place:first-child .card__title", text: /Game 01/i
    eventually("the swap should be undone") { stored.first == [ 1, @cards.first ] }
    assert_selector "button[aria-label='Undo the last change'][disabled]"
  end

  test "a collection card dragged onto a place takes it, and a queue card dragged onto another moves" do
    Catalog::CardSeason.where(id: @cards.first(2)).update_all(duel_attack: 10, duel_defence: 5)
    open_editor
    assert_selector ".deck-credits__figure", text: "38 / 90"

    drag(entry(@cards.fourth), place(2))
    assert_selector ".deck-formation__status", visible: :all, text: "Game 04 replaces Game 02, cost 31 of 90"
    eventually("the swap should be saved") { stored.second == [ 2, @cards.fourth ] }

    drag(place(1), place(3))
    assert_selector ".deck-formation__status", visible: :all, text: "Game 01 moves to place 3"
    assert_selector ".deck-queue__place:nth-child(3) .card__title", text: /Game 01/i
    eventually("the move should be saved") { stored.map(&:last) == [ @cards.fourth, @cards.third, @cards.first ] }
  end

  test "a card too dear for the budget is refused with its reason and nothing is saved" do
    cards = @cards
    Catalog::CardSeason.where(id: cards.first(7) + [ cards[7] ]).update_all(duel_attack: 10, duel_defence: 5)
    Catalog::CardSeason.where(id: cards[4..6]).update_all(duel_attack: 5, duel_defence: 3)
    cards.first(7).each_with_index { |card, index| Game::SwapDeckCard.new.call(player: @player, token: @deck.token, slot: index + 1, card_season_id: card).value! }
    open_editor
    assert_selector ".deck-credits__figure", text: "84 / 90"

    drag(entry(cards[7]), place(5))

    assert_selector ".deck-formation__status", visible: :all, text: "Too expensive"
    assert_equal cards.first(7), stored.map(&:last)
  end

  test "the keyboard moves the selected card by the bar and swaps with the arrow keys and Enter" do
    open_editor
    place(2).send_keys(:enter)
    assert_selector ".deck-place[aria-pressed=true]", count: 1
    find("[aria-label='Move Game 02 forward']").send_keys(:enter)

    assert_selector ".deck-formation__status", visible: :all, text: "Game 02 moves to place 1"
    eventually("the move should be saved") { stored.first == [ 1, @cards.second ] }

    assert_selector "[aria-label='Move Game 02 forward'][aria-disabled=true]"
    entry(@cards.fourth).send_keys(:right)
    page.send_keys(:enter)
    assert_selector ".deck-formation__status", visible: :all, text: "replaces Game 02"
    eventually("the swap should be saved") { stored.first.last != @cards.second }
  end

  test "a game deck says it was made by the game until its first change" do
    Game::Deck.where(player_id: @player.id).delete_all
    ranked_cards(@player, 8)
    Game::CreateGameDecks.new.call(player: @player).value!
    deck = Game::Deck.where(player_id: @player.id).order(:id).first
    @deck = deck
    open_editor(deck, locale: :fr)
    assert_text "Créé par le jeu"

    place(1).click
    first = find(".deck-entry__button", match: :first)
    first.click
    assert_no_text "Créé par le jeu"
    eventually("the first change should be saved") { deck.reload.edited_at.present? }

    visit duels_path(locale: :fr)
    assert_selector ".deck-row", count: 3
    assert_selector ".deck-row", text: "CRÉÉ PAR LE JEU", count: 2
  end
end
