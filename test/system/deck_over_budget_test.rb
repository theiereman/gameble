require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/live_duels"

# A deck saved under an earlier price that passes the budget keeps its row, cannot be picked for a duel and comes
# back within the budget by swaps and removals in the editor.
class DeckOverBudgetTest < ApplicationSystemTestCase
  include SteamSignIn
  include LiveDuels

  setup do
    @player = accounts_players(:player)
    @friend = accounts_players(:moderator)
    @friend.update!(persona_name: "Hugo")
    befriend(@player, @friend)
    @cards = ranked_cards(@player, 10, titles: Array.new(10) { format("Game %02d", it + 1) })
    Catalog::CardSeason.where(id: @cards.first(7)).update_all(duel_attack: 8, duel_defence: 3)
    Catalog::CardSeason.where(id: @cards[7]).update_all(duel_attack: 10, duel_defence: 3)
    Catalog::CardSeason.where(id: @cards.last(2)).update_all(duel_attack: 2, duel_defence: 1)
    @deck = Game::CreateDeck.new.call(player: @player, name: "Vieux briscards").value!
    @cards.first(8).each.with_index(1) { |id, slot| Game::DeckCard.create!(deck: @deck, slot:, card_season_id: id, card_id: card_of(id)) }
    sign_in_browser(@player.steam_id)
  end

  test "the row reads over budget in words, the challenge sheet lists the deck unavailable, and the editor brings it back within 85" do
    visit decks_path(locale: :en)
    assert_selector ".deck-row__note--over", text: "OVER BUDGET · 98 / 85"
    assert_selector ".deck-row__excess", text: "13 POINTS TO REMOVE"
    assert_no_selector ".deck-row__cost"

    visit duels_path(locale: :en)
    click_on "Challenge a friend"
    wait_for_dialog_to_finish_opening("#challenge-friend-sheet")
    within("#challenge-friend-sheet") do
      assert_selector "input[name=deck_token][disabled]"
      assert_selector ".duel-challenge__deck-cost", text: "Deck over budget"
    end

    visit deck_path(locale: :en, token: @deck.token)
    assert_selector ".deck-editor__refusal", text: "Over budget: 13 points to remove to get back to 85."
    assert_selector "[data-deck-editor-target=save] button[disabled], [data-deck-editor-target=save] [aria-disabled=true]"
    find(".deck-place[data-ref='#{ref_of(@cards[7])}']").click
    find(".deck-entry__button[data-ref='#{ref_of(@cards[8])}']").click
    assert_selector ".deck-formation__status", text: /replaces/
    assert_selector ".deck-formation__credits", text: %r{cost 87 / 85}i
    assert_selector ".deck-editor__refusal", text: "Over budget: 2 points to remove to get back to 85."
    assert_selector "[data-deck-editor-target=save] button[disabled], [data-deck-editor-target=save] [aria-disabled=true]"

    find(".deck-place[data-ref='#{ref_of(@cards[0])}']").click
    find(".deck-entry__button[data-ref='#{ref_of(@cards[9])}']").click
    assert_selector ".deck-formation__credits", text: %r{cost 78 / 85}i
    assert_no_selector ".deck-editor__refusal", text: "Over budget"
    click_on "Save"

    assert_selector ".deck-row__cost", text: "78 / 85 CREDITS"
    assert_no_selector ".deck-row__note--over"
  end
end
