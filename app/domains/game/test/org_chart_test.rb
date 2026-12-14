require "test_helper"
require_relative "../../../../test/support/active_titles"
require_relative "../../catalog/test/support/season_records"
require_relative "../../accounts/test/support/player_records"

class Game::OrgChartTest < ActiveSupport::TestCase
  include ActiveTitles
  include SeasonRecords
  include PlayerRecords

  NOW = Time.utc(2026, 12, 9, 12)

  setup do
    travel_to NOW
    catalog_seasons(:one).update_columns(published_at: NOW - 10.days)
    @viewer = accounts_players(:player)
  end

  def newcomer(number, **attributes)
    create_player(steam_id: "7656119796050#{1000 + number}", persona_name: "Member #{number}", **attributes)
  end

  def posted(number, grade: 2, sets: 0, service: "archives", **attributes)
    newcomer(number, **attributes).tap do |player|
      wear_post(player, service:, grade:)
      complete_sets(player, sets, first: 900_000 + 100 * number, reached_at: NOW - 1.day)
    end
  end

  def chart(viewer = @viewer) = Game::OrgChart.call(viewer, now: NOW)
  def archives(result = chart) = result.columns.find { it.service == "archives" }
  def grouped(column) = column.groups.map { |group| [ group.grade, group.members.map { [ it.player.id, it.figure ] } ] }

  test "a service's column groups its posted members by grade from 5 to 2, each sorted by season figure, under the season's total" do
    low = posted(1, sets: 3)
    high = posted(2, sets: 5)
    senior = posted(3, grade: 4, sets: 1)
    complete_sets(low, 2, first: 990_000, reached_at: NOW - 20.days)

    column = archives

    assert_equal [ 9, 3 ], [ column.total, column.posted ]
    assert_equal [ [ 4, [ [ senior.id, 1 ] ] ], [ 2, [ [ high.id, 5 ], [ low.id, 3 ] ] ] ], grouped(column)
  end

  test "a service nobody wears holds its total and no group" do
    posted(1, sets: 1)

    strategy = chart.columns.find { it.service == "strategy" }

    assert_equal [ 0, [] ], [ strategy.posted, strategy.groups ]
    assert_equal Game::Services::KEYS, chart.columns.map(&:service)
  end

  test "banned, deleted, bot, dormant and inactive members are left out; an active member with no post is unposted" do
    kept = posted(1, sets: 1)
    posted(2, sets: 1, bot_of_id: kept.id)
    gradeless_bot = newcomer(5, bot_of_id: accounts_players(:moderator).id)
    claim_bonus_days(gradeless_bot, 1)
    posted(6, sets: 1).update_columns(deleted_at: NOW, steam_id: nil)
    banned = accounts_players(:banned)
    wear_post(banned)
    dormant = newcomer(3)
    give_grade!(dormant, "archives", 3)
    wear_service!(dormant, "archives")
    claim_bonus_days(dormant, 1, last: Game::DailyBonusClaim.day_of(NOW) - 40)
    idle = newcomer(4)
    claim_bonus_days(idle, 1)

    result = chart

    assert_equal [ [ 2, [ [ kept.id, 1 ] ] ] ], grouped(archives(result))
    assert_equal [ idle.id ], result.unposted.map { it.player.id }
    assert_equal [ 2, 1 ], [ result.active_count, result.posted_count ]
  end

  test "with no seat yet the Committee is five vacant seats in service order" do
    assert_equal Game::Services::KEYS.map { [ it, nil, false ] }, chart.committee.map { [ it.service, it.player, it.held ] }
  end

  test "a seat holder sits in the Committee only, counted in their service, and reads their seat as their post" do
    holder = posted(1, grade: 3, sets: 4)
    seat!("archives", 1, holder)

    result = chart

    assert_equal [ "archives", holder, true ], result.committee.first.then { [ it.service, it.player, it.held ] }
    assert_equal [ false ], result.committee.drop(1).map(&:held).uniq
    assert_equal [ 1, [] ], archives(result).then { [ it.posted, it.groups ] }
    place = Game::OrgChart.place(holder, now: NOW)
    assert_equal [ Game::WornTitle::Seat.new("archives"), 4, :running ], [ place.title, place.figure, place.race.state ]
  end

  test "a member whose profile the viewer cannot see is not shown, with their figure; the viewer's own row is marked" do
    hidden = posted(1, sets: 2, visibility: "private")
    wear_post(@viewer)

    members = archives.groups.flat_map(&:members)

    assert_equal [ [ hidden.id, 2, false, false ], [ @viewer.id, 0, true, true ] ], members.map { [ it.player.id, it.figure, it.shown, it.me ] }
  end

  test "a visitor sees public members only and has no place" do
    shown = posted(1, sets: 2)
    friends_only = posted(2, sets: 1, visibility: "friends_only")

    members = archives(chart(nil)).groups.flat_map(&:members)

    assert_equal [ [ shown.id, true ], [ friends_only.id, false ] ], members.map { [ it.player.id, it.shown ] }
    assert_nil Game::OrgChart.place(nil, now: NOW)
  end

  test "a graded player's place reads their post, season figure, share of the service's total and seat race" do
    leader = posted(1, grade: 3, sets: 5)
    wear_post(@viewer, grade: 3)
    complete_sets(@viewer, 2, reached_at: NOW - 1.day)

    place = Game::OrgChart.place(@viewer, now: NOW)

    assert_equal [ Game::WornTitle::Post.new("archives", 3), "archives", 2, 7, 29 ], [ place.title, place.service, place.figure, place.total, place.share ]
    assert_equal [ 2, 3 ], [ place.race.entries.find(&:me).rank, place.race.ahead_gap ]
    assert_equal leader.id, place.race.entries.first.player.id
  end

  test "a grade 3 player in a service where nobody has counted anything this season finds the seat vacant" do
    wear_post(@viewer, grade: 3)

    assert_equal :vacant, Game::OrgChart.place(@viewer, now: NOW).race.state
  end

  test "a player with no post has a place with no title" do
    claim_bonus_days(@viewer, 1)

    assert_nil Game::OrgChart.place(@viewer, now: NOW).title
  end

  test "with no published season the figures run from the start" do
    early = posted(1, sets: 1)
    complete_sets(early, 2, first: 990_000, reached_at: NOW - 400.days)
    unpublish_seasons!

    assert_equal [ 3, [ [ 2, [ [ early.id, 3 ] ] ] ] ], archives.then { [ it.total, grouped(it) ] }
  end
end
