require "test_helper"
require "support/decks"
require "support/presences"

# The season duel ranking: a rating per player and season that moves once after each duel between two players.
class Game::SeasonRatingsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include Decks

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    Presences.open(@lea, @hugo)
    Game::Friendship.create!(low_player_id: [ @lea.id, @hugo.id ].min, high_player_id: [ @lea.id, @hugo.id ].max)
    arena_deck_of(@lea)
    arena_deck_of(@hugo)
    capsules_drawable_from(Catalog::CardSeasonFacts.call.find(arena_editions(pool_appids).values.first).season)
  end

  # The decks' season holds one tier only: a card of each other tier lets the winner's duel capsule be drawn from it.
  def capsules_drawable_from(season)
    Catalog::Rarity::TIERS.keys.drop(1).each do |tier|
      prefix = "tier-#{tier}"
      seed_card_seasons([ 0.1 ], season:, prefix:)
      rate(Catalog::CardSeasonFacts.call.where(season_id: season.id).select { it.card.slug.start_with?("#{prefix}-") }.map(&:id), tier)
    end
  end

  def played_duel
    challenge = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token).value!
    duel = Game::AcceptChallenge.new.call(player: @hugo, token: challenge.token, move_number: challenge.move_number).value!
    until duel.reload.state == "finished"
      turn = duel.awaited_turn
      { challenger: @lea, opponent: @hugo }.each { |role, player| Game::PlaceCards.new.call(player:, token: duel.token, turn:, cards: cheapest(duel, role)) }
    end
    duel
  end

  # The cheapest card of the hand on the first free open slot, when the turn's energy pays for it.
  def cheapest(duel, role)
    board = duel.revealed_board
    rules = Game::DuelRules.arena
    card = board.hand(role).min_by { board.card(role, it).cost }
    slot = rules::SLOTS.find { rules.open?(it, board.turn) && board.slots(role)[it].nil? }
    return [] if card.nil? || slot.nil? || board.card(role, card).cost > board.energy

    [ { card:, slot: } ]
  end

  def ratings = Game::ArenaRating.where(season: Game::SeasonDuels.season).order(:player_id).pluck(:player_id, :rating, :wins, :losses, :draws)

  test "the expected score and the step follow the chess rule, fast for ten games then settled" do
    [
      [ 1200, 1200, 1.0, 0, 20 ], [ 1200, 1200, 0.0, 0, -20 ], [ 1200, 1200, 0.5, 0, 0 ],
      [ 1200, 1400, 1.0, 3, 30 ], [ 1400, 1200, 1.0, 12, 5 ], [ 1200, 1200, 1.0, 10, 10 ]
    ].each do |rating, other, score, games, change|
      assert_equal change, Game::SeasonElo.change(rating:, other:, score:, games:), [ rating, other, score, games ].inspect
    end
  end

  test "a finished duel between two players moves both ratings once, from 1200, and a second run changes nothing" do
    duel = perform_enqueued_jobs(only: Game::RateSeasonDuelJob) { played_duel }
    winner, loser = duel.result == "challenger" ? [ @lea, @hugo ] : [ @hugo, @lea ]
    expected = { winner.id => [ 1220, 1, 0, 0 ], loser.id => [ 1180, 0, 1, 0 ] }
    expected = { @lea.id => [ 1200, 0, 0, 1 ], @hugo.id => [ 1200, 0, 0, 1 ] } if duel.result == "draw"

    assert_equal expected.sort.map { |id, row| [ id, *row ] }, ratings
    assert_equal expected.transform_values { [ 1200, it.first ] }, duel.seats.reload.to_h { [ it.player_id, [ it.rating_before, it.rating_after ] ] }
    assert_equal Dry::Monads::Failure(:not_rated), Game::RateSeasonDuel.new.call(duel_id: duel.id)
  end

  test "a practice duel is not rated" do
    duel = Game::StartPracticeDuel.new.call(player: @lea).value!
    duel.update_columns(state: "finished", result: "challenger", ending: "points", ended_at: Time.current)

    assert_equal Dry::Monads::Failure(:not_rated), Game::RateSeasonDuel.new.call(duel_id: duel.id)
    assert_empty ratings
  end

  test "the ladder ranks the best rating first, the earlier of a tie ahead, and a player without a duel at 1200 unranked" do
    season = Game::SeasonDuels.season
    Game::ArenaRating.create!(player_id: @lea.id, season:, rating: 1240, wins: 2, updated_at: 2.hours.ago)
    Game::ArenaRating.create!(player_id: @hugo.id, season:, rating: 1240, wins: 2, updated_at: 1.hour.ago)
    third = accounts_players(:administrator)
    Game::ArenaRating.create!(player_id: third.id, season:, rating: 1300, wins: 3)

    assert_equal [ [ 1, third.id ], [ 2, @lea.id ], [ 3, @hugo.id ] ], Game::SeasonRanking.top.map { [ it.rank, it.player_id ] }
    assert_equal 3, Game::SeasonRanking.of(@hugo).rank
    assert_equal [ nil, 1200 ], Game::SeasonRanking.of(accounts_players(:banned)).then { [ it.rank, it.rating ] }
  end

  test "a banned player leaves the ladder, and those behind move up" do
    rated_in_season(@lea, 1300, wins: 3)
    rated_in_season(@hugo, 1240, wins: 2)
    Accounts::BanPlayer.new.call(staff: accounts_players(:administrator), player: @lea, reason: "cheating").value!

    assert_equal [ [ 1, @hugo.id ] ], Game::SeasonRanking.top.map { [ it.rank, it.player_id ] }
    assert_equal 1, Game::SeasonRanking.of(@hugo).rank
  end

  test "a duel ended by a ban is rated for the player who stays" do
    challenge = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token).value!
    Game::AcceptChallenge.new.call(player: @hugo, token: challenge.token, move_number: challenge.move_number).value!

    perform_enqueued_jobs(only: Game::RateSeasonDuelJob) do
      Accounts::BanPlayer.new.call(staff: accounts_players(:administrator), player: @hugo, reason: "cheating").value!
    end

    assert_equal [ [ @lea.id, 1220, 1, 0, 0 ], [ @hugo.id, 1180, 0, 1, 0 ] ].sort, ratings
  end
end
