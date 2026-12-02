require "test_helper"
require_relative "../../support/decks"
require_relative "../../support/game_packs"

# Editing a deck one change at a time: a card put in a place or taken out, a card moved in the queue. A game deck keeps its
# cards on the first change and stops following the collection; a change past the budget or a second edition of a game is refused.
class Game::DeckPlacesTest < ActiveSupport::TestCase
  include Decks
  include GamePacks

  setup do
    @player = accounts_players(:player)
    @deck = Game::CreateDeck.new.call(player: @player).value!
    @cards = ranked_cards(@player, 4)
  end

  def swap(slot, card_season_id, deck: @deck) = Game::SwapDeckCard.new.call(player: @player, token: deck.token, slot:, card_season_id:)

  def move(from, to, deck: @deck) = Game::MoveDeckCard.new.call(player: @player, token: deck.token, from:, to:)

  def stored(deck = @deck) = Game::DeckCard.where(deck_id: deck.id).order(:slot).pluck(:slot, :card_season_id)

  def expensive(card_season_id, attack, defence) = Catalog::CardSeason.where(id: card_season_id).update_all(duel_attack: attack, duel_defence: defence)

  test "a card put in a place is stored there and answers the eight places, with one event" do
    places = swap(3, @cards.first).value!

    assert_equal [ nil, nil, @cards.first ] + [ nil ] * 5, places
    assert_equal [ [ 3, @cards.first ] ], stored
    assert_not_nil @deck.reload.edited_at
    assert_equal [ { player_id: @player.id, deck_id: @deck.id, slot: 3, card_season_id: @cards.first } ], game_events(@player, Game::DeckCardSwapped).map(&:data)
  end

  test "swapping the card already there writes nothing, and a blank takes the card out" do
    swap(1, @cards.first).value!

    assert_no_difference -> { Rails.configuration.event_store.read.count } do
      swap(1, @cards.first).value!
    end
    assert_equal [ nil ] * 8, swap(1, nil).value!
    assert_empty stored
  end

  test "an edition of the same game replaces the card in its own place and is refused in another" do
    second = second_editions([ @cards.first ]).sole
    hold(@player, second)
    rank([ second ])
    swap(1, @cards.first).value!

    assert_equal :game_already_in_deck, swap(2, second).failure
    assert_equal second, swap(1, second).value!.first
  end

  test "a card past the budget, one not owned and one with no duel values are refused, and nothing is written" do
    cards = ranked_cards(@player, 7)
    Catalog::CardSeason.where(id: cards).update_all(duel_attack: 10, duel_defence: 5)
    cards.first(6).each_with_index { |card, index| swap(index + 1, card).value! }
    unranked = published_cards(1).last.sole
    hold(@player, unranked)
    stranger = published_cards(1).last.sole

    assert_no_difference -> { Game::DeckCard.count } do
      assert_equal :over_budget, swap(7, cards.last).failure
      assert_equal :card_not_owned, swap(7, stranger).failure
      assert_equal :not_yet_ranked, swap(7, unranked).failure
      assert_equal :place_not_found, swap(9, cards.first).failure
    end
    assert_equal [ cards.last ], swap(1, cards.last).value!.compact - cards.first(6).drop(1)
  end

  test "moving a card shifts the ones between and keeps the empty places" do
    swap(1, @cards.first).value!
    swap(2, @cards.second).value!
    swap(4, @cards.third).value!

    assert_equal [ @cards.second, nil, @cards.third, nil, nil, nil, nil, @cards.first ], move(1, 8).value!
    assert_equal [ [ 1, @cards.second ], [ 3, @cards.third ], [ 8, @cards.first ] ], stored
    assert_equal :place_not_found, move(0, 2).failure
  end

  test "the first change to a game deck stores its cards and ends its game-made state" do
    ranked_cards(@player, 8)
    Game::Deck.where(player_id: @player.id).delete_all
    Game::CreateGameDecks.new.call(player: @player).value!
    deck = Game::Deck.where(player_id: @player.id).where.not(recipe: nil).order(:id).first
    before = Game::EffectiveDeck.for(deck, Game::OwnedCandidates.call(@player))

    assert_nil deck.edited_at
    after = move(1, 2, deck:).value!

    assert_equal before.values_at(1, 0, *2..7), after
    assert_not_nil deck.reload.edited_at
    assert_equal after, stored(deck).map(&:last)
  end
end
