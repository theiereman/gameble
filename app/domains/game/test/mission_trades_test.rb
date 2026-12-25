require "test_helper"
require_relative "support/game_trades"
require_relative "support/mission_records"

# The trade mission: finished for both players on the day the trade is accepted, whoever proposed it.
class Game::MissionTradesTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include GameTrades
  include MissionRecords

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    @hers = catalog_card_seasons(:common_card_one).id
    @his = catalog_card_seasons(:uncommon_card_one).id
    @day = mission_day("trade")
    make_friends(@lea, @hugo)
    give_copies(@lea, @hers, 2)
    give_copies(@hugo, @his, 2)
  end

  def morning(day = @day) = day.in_time_zone("UTC") + 9.hours
  def propose = Game::ProposeTrade.new.call(player: @lea, recipient: @hugo, offer: { @hers => 1 }, request: { @his => 1 }).value!
  def answer(operation, trade, player, **terms) = operation.new.call(player:, trade_id: trade.id, revision: trade_revision(trade.id), **terms).value!

  def accept_at_once = answer(Game::AcceptTrade, propose, @hugo)
  def decline = answer(Game::DeclineTrade, propose, @hugo)

  def accept_a_counter_offer
    trade = propose
    answer(Game::CounterTrade, trade, @hugo, offer: { @his => 2 }, request: { @hers => 1 })
    answer(Game::AcceptTrade, trade, @lea)
  end

  def accept_the_day_after
    trade = travel_to(morning(@day - 1)) { propose }
    travel_to(morning)
    answer(Game::AcceptTrade, trade, @hugo)
  end

  { accept_at_once: true, decline: false, accept_a_counter_offer: true, accept_the_day_after: true }.each do |ending, finished|
    test "#{ending.to_s.humanize(capitalize: false)}: the trade mission is #{"not " unless finished}finished for both players" do
      travel_to(morning) unless ending == :accept_the_day_after
      send(ending)

      [ @lea, @hugo ].each { assert_equal finished ? "1 / 1" : "0 / 1", mission_progress(it, "trade") }
      record_missions
      [ @lea, @hugo ].each do |player|
        assert_equal finished ? [ [ "trade", @day, latest_trade.closed_at ] ] : [],
          mission_completions(player).map { [ it.mission, it.period_start, it.completed_at ] }
      end
    end
  end

  test "a trade enqueues one job per player, and none on a day without its mission" do
    travel_to(morning) { accept_at_once }
    assert_equal [ @lea.id, @hugo.id ].sort, mission_completion_jobs.map { it["arguments"].first }.sort

    clear_enqueued_jobs
    travel_to(morning(mission_day_without("trade", from: @day))) { accept_at_once }
    assert_empty mission_completion_jobs
  end
end
