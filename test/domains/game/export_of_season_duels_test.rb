require "test_helper"
require_relative "../../support/presences"
require_relative "../../support/decks"
require_relative "../../../app/domains/game/test/support/friendships"
require_relative "../../../app/domains/accounts/test/support/player_records"

# The data export lists a player's season decks, ratings and season duels; one under way shows only what their seat sees.
class Game::ExportOfSeasonDuelsTest < ActiveSupport::TestCase
  include Decks
  include Friendships
  include PlayerRecords

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    Presences.open(@lea, @hugo)
    make_friends(@lea, @hugo)
    @deck = arena_deck_of(@lea)
    arena_deck_of(@hugo)
    challenge = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token).value!
    @duel = Game::AcceptChallenge.new.call(player: @hugo, token: challenge.token, move_number: challenge.move_number).value!
    draw_cheapest_first(@duel)
  end

  def place(player, role)
    card = @duel.draw_order(role).first
    Game::PlaceCards.new.call(player:, token: @duel.token, turn: 1, cards: [ { card:, slot: 2 } ]).value!
    @duel.reload
    slug(@duel.snapshot(role)[card][:card_id])
  end

  def slug(card_id) = Catalog::CardFaces.call([ card_id ], locale: :en).fetch(card_id).slug

  def export(player) = PlayerExport.new(fresh_player(player.id), locale: :en).to_h

  test "the season decks and ratings are the player's own" do
    rated_in_season(@lea, 1240, wins: 2)

    assert_equal [ [ "Season deck", @deck.card_ids.map { slug(it) } ] ], export(@lea)[:seasonDecks].map { [ it[:name], it[:games].pluck(:slug) ] }
    assert_equal [ { season: Game::SeasonDuels.season, rating: 1240, wins: 2, losses: 0, draws: 0 } ], export(@lea)[:seasonRatings]
    assert_empty export(@hugo)[:seasonRatings]
  end

  test "a duel under way shows the hand and the committed card of its player, and only the number of the other side's cards" do
    mine = place(@lea, :challenger)

    own, theirs = export(@lea)[:ongoingDuels].sole, export(@hugo)[:ongoingDuels].sole
    assert_equal [ 1, [ mine ], 4, [] ], [ own[:turn], own[:you][:placed].map { it[:card][:slug] }, own[:you][:hand].size, own[:journal] ]
    assert_equal({ score: 0, cardsInHand: 4 }, theirs[:opponent])
    assert_empty theirs[:you][:placed]
  end

  test "a finished duel lists the cards each side placed, turn by turn" do
    placed = [ place(@lea, :challenger), place(@hugo, :opponent) ]
    @duel.update_columns(state: "finished", result: "challenger", ending: "points", ended_at: Time.current)

    turn = export(@lea)[:duels].sole[:turns].first
    assert_equal placed, [ turn[:you], turn[:opponent] ].map { it.sole[:card][:slug] }
    assert_equal 3, turn[:you].sole[:lane]
  end
end
