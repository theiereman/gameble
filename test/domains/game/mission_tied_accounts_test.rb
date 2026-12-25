require "test_helper"
require_relative "../../../app/domains/game/test/support/lanes_duels"
require_relative "../../../app/domains/game/test/support/game_trades"
require_relative "../../../app/domains/game/test/support/mission_records"
require_relative "../../../app/domains/game/test/support/duel_endings"
require_relative "../../../app/domains/market/test/support/market_signals"

# A trade or a duel between tied accounts counts for no mission while the tie is in force, and a tie found later undoes nothing.
class Game::MissionTiedAccountsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LanesDuels
  include GameTrades
  include MissionRecords
  include DuelEndings
  include MarketSignals

  MEETINGS = %w[trade duel].freeze

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
  end

  def open_day_of(mission)
    travel_to(mission_day(mission).in_time_zone("UTC") + 9.hours)
    befriended_with_decks if mission == "duel"
  end

  def meet(mission)
    return end_on_points(duel_of(:lanes), winner: :challenger) if mission == "duel"

    trade_with(@hugo)
  end

  def trade_with(friend)
    conclude_trade(@lea, friend, offer: { catalog_card_seasons(:common_card_one).id => 1 }, request: { catalog_card_seasons(:uncommon_card_one).id => 1 })
  end

  def tie! = tie_accounts!(@lea, @hugo, "one_way_trades")

  def set_the_tie_aside
    Game::Market::ReviewTie.new.call(player: accounts_players(:administrator), account_token: @lea.token, other_token: @hugo.token, decision: "unlinked").value!
  end

  def collect(mission) = Game::Missions::CollectCapsule.new.call(player: @lea, mission:, period_start: Time.current.utc.to_date)

  MEETINGS.each do |mission|
    test "a #{mission} between tied accounts counts for neither, then for both once staff set the tie aside" do
      open_day_of(mission)
      tie!
      record_missions { meet(mission) }

      [ @lea, @hugo ].each do |player|
        assert_equal "0 / 1", mission_progress(player, mission)
        assert_equal 0, mission_completion_count(player)
      end
      assert_equal :mission_not_finished, collect(mission).failure

      set_the_tie_aside

      [ @lea, @hugo ].each { assert_equal "1 / 1", mission_progress(it, mission) }
      assert_predicate collect(mission), :success?
    end

    test "a #{mission} mission finished before the tie is found stays finished, and its capsule is collected" do
      open_day_of(mission)
      record_missions { meet(mission) }
      tie!

      assert_equal "1 / 1", mission_progress(@lea, mission)
      assert_predicate collect(mission), :success?
    end
  end

  test "a trade with another player still counts beside one with a tied account" do
    open_day_of("trade")
    tie!
    trade_with(@hugo)
    assert_equal "0 / 1", mission_progress(@lea, "trade")

    trade_with(accounts_players(:administrator))

    assert_equal "1 / 1", mission_progress(@lea, "trade")
  end

  test "a tied account is none of the week's friends and none of its duels" do
    travel_to(mission_week("weekly_friends").in_time_zone("UTC") + 9.hours)
    tie!
    trade_with(@hugo)
    trade_with(accounts_players(:administrator))
    assert_equal "1 / 3", mission_progress(@lea, "weekly_friends")
    assert_equal "0 / 3", mission_progress(@hugo, "weekly_friends")

    travel_to(mission_week("weekly_duels").in_time_zone("UTC") + 9.hours)
    unfriend!(@lea, @hugo)
    befriended_with_decks
    meet("duel")
    [ @lea, @hugo ].each { assert_equal "0 / 5", mission_progress(it, "weekly_duels") }
  end
end
