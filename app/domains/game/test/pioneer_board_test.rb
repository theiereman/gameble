require "test_helper"
require "support/game_sets"
require_relative "../../accounts/test/support/player_records"
require_relative "../../catalog/test/support/season_records"
require_relative "../../catalog/test/support/card_seasons"

class Game::PioneerBoardTest < ActiveSupport::TestCase
  include GameSets
  include PlayerRecords
  include SeasonRecords
  include CardSeasons

  NOW = Time.utc(2026, 11, 18, 12)
  MONDAY = Time.utc(2026, 11, 16)

  def player(number, **attributes) = create_player(steam_id: (76561197960500000 + number).to_s, **attributes)

  def discover(player, card_season_ids, at: NOW)
    Game::FirstDiscovery.insert_all!(Array(card_season_ids).map do |card_season_id|
      { card_season_id:, player_id: player.id, discovered_at: at, created_at: at, updated_at: at }
    end)
  end

  def standings(period)
    Game::PioneerBoard.rows(Game::PioneerBoard.ranked(period, now: NOW).to_a).map { [ it.player, it.rank, it.count ] }
  end

  test "players rank by discoveries, ties share a rank and the one who reached the count first comes first" do
    _season, cards = published_cards(7)
    first, later, earlier = player(1), player(2), player(3)
    discover(first, cards[0, 3])
    discover(later, cards[3], at: NOW - 1.hour)
    discover(later, cards[4], at: NOW - 10.minutes)
    discover(earlier, cards[5, 2], at: NOW - 2.hours)

    assert_equal [ [ first, 1, 3 ], [ earlier, 2, 2 ], [ later, 2, 2 ] ], standings(:week)
  end

  test "banned and deleted players are neither ranked nor counted" do
    _season, cards = published_cards(3)
    active = player(1)
    discover(active, cards[0])
    discover(player(2, deleted_at: NOW, steam_id: nil), cards[1, 2])

    assert_equal [ [ active, 1, 1 ] ], standings(:total)
  end

  test "the week starts on Monday at midnight UTC" do
    _season, cards = published_cards(2)
    pioneer = player(1)
    discover(pioneer, cards[0], at: MONDAY - 1.second)
    discover(pioneer, cards[1], at: MONDAY)

    assert_equal [ [ pioneer, 1, 1 ] ], standings(:week)
    assert_equal [ [ pioneer, 1, 2 ] ], standings(:total)
  end

  test "the season credits each card to its published edition's pioneer, the total to its earliest edition's pioneer" do
    _old, old_cards = published_cards(2)
    earliest, later = player(1), player(2)
    discover(earliest, old_cards, at: NOW - 1.day)
    season = published_season!
    rows = Catalog::CardSeasonFacts.call.where(id: old_cards).order(:id).pluck(:card_id).each_with_index.map do |card_id, index|
      { card_id:, season_id: season.id, prestige_score: 0.5, rating: 90, rarity: 1, number: index + 1 }
    end
    discover(later, insert_card_seasons!(rows))

    assert_equal [ [ later, 1, 2 ] ], standings(:season)
    assert_equal [ [ earliest, 1, 2 ] ], standings(:total)
  end

  test "the viewer's place gives their rank, count and page; nobody, a banned viewer or one without a discovery has none" do
    _season, cards = published_cards(101)
    50.times { |index| discover(player(index + 1), cards[index * 2, 2]) }
    viewer = player(99)
    discover(viewer, cards[100])

    assert_equal Game::PioneerBoard::Place.new(rank: 51, count: 1, page: 2), Game::PioneerBoard.place(viewer, :week, now: NOW)
    assert_nil Game::PioneerBoard.place(nil, :week, now: NOW)
    assert_nil Game::PioneerBoard.place(player(100), :week, now: NOW)
    viewer.update!(banned_at: NOW)
    assert_nil Game::PioneerBoard.place(viewer, :week, now: NOW)
  end

  test "the board holds the top three and the viewer's place" do
    _season, cards = published_cards(4)
    players = Array.new(4) { player(it) }
    players.each_with_index { |each, index| discover(each, cards[index], at: NOW - index.minutes) }

    board = Game::PioneerBoard.board(:week, viewer: players.first, now: NOW)

    assert_equal players.reverse.first(3), board.rows.map(&:player)
    assert_equal Game::PioneerBoard::Place.new(rank: 1, count: 1, page: 1), board.place
    assert_equal [ 1, 1, 1 ], board.rows.map(&:rank)
  end

  test "the week stays the week, the second period follows the scope" do
    assert_equal :week, Game::PioneerBoard.period_for(:week, :current)
    assert_equal :season, Game::PioneerBoard.period_for(:season, :current)
    assert_equal :total, Game::PioneerBoard.period_for(:season, :all)
  end
end
