require "test_helper"
require_relative "support/service_grades"
require_relative "support/game_trades"
require_relative "support/discoveries"
require_relative "../../accounts/test/support/player_records"
require_relative "../../../../test/support/duels"

class Game::BrotherhoodWeekTest < ActiveSupport::TestCase
  include ServiceGrades
  include GameTrades
  include Discoveries
  include PlayerRecords
  include Duels

  NOW = Time.utc(2031, 1, 15, 12, 0)
  MONDAY = Time.utc(2031, 1, 13)

  setup do
    travel_to NOW
    @member = accounts_players(:player)
    @other = accounts_players(:moderator)
  end

  def week(now = NOW) = Game::BrotherhoodWeek.call(now:)
  def figure(name, now = NOW) = week(now)[:figures].fetch(name)

  def discover_on(count, at)
    @card_season_id ||= 900_000
    discoveries!(@member, Array.new(count) { @card_season_id += 1 }, at:)
  end

  def accept_trade(proposer, recipient, at)
    create_trade_row!(proposer, recipient, status: "accepted", proposed_at: at - 1.hour, expires_at: at + 1.day, closed_at: at)
  end

  def finish_duel(at, practice: false, rules_version: 3)
    duel = active_duel
    duel.update!(state: "finished", result: "draw", ended_at: at, mode: practice ? "practice" : "live")
    duel.update_columns(rules_version:, ending: ("points" if rules_version > 1))
  end

  test "the week is the ISO week of the UTC date" do
    assert_equal 3, week[:week]
  end

  test "a rising week counts Monday midnight to now against the same span of last week" do
    discover_on(3, MONDAY)
    discover_on(2, NOW)
    discover_on(4, MONDAY - 1.week)
    discover_on(5, NOW - 1.week + 1.second)

    assert_equal({ count: 5, last_week: 4, sub: 2 }, figure(:discoveries))
  end

  test "a trade accepted only this week has nothing to compare with, and counts its two members" do
    accept_trade(@member, @other, NOW - 1.hour)
    accept_trade(@other, @member, NOW - 2.hours)
    create_trade_row!(@member, @other, status: "open", proposed_at: NOW, expires_at: NOW + 1.day)

    assert_equal({ count: 2, last_week: 0, sub: 2 }, figure(:trades))
  end

  test "on Monday at 00:05 the week holds the first five minutes of each week" do
    monday = MONDAY + 5.minutes
    discover_on(1, MONDAY + 4.minutes)
    discover_on(1, MONDAY - 1.week + 1.minute)
    discover_on(1, MONDAY - 1.week + 6.minutes)

    assert_equal({ count: 1, last_week: 1, sub: 1 }, figure(:discoveries, monday))
  end

  test "duels count the finished ones since the beta, practice left out" do
    finish_duel(NOW - 1.hour)
    finish_duel(NOW - 1.hour, practice: true)
    finish_duel(NOW - 1.hour, rules_version: 1)
    finish_duel(NOW - 1.week - 1.hour)

    assert_equal({ count: 1, last_week: 1, sub: nil }, figure(:duels))
  end

  test "active members are those with a bonus in the last 30 days, now and 7 days ago; bots are never counted" do
    claim_bonus_days(@member, 1)
    claim_bonus_days(@other, 1, last: Game::DailyBonusClaim.day_of(NOW - 8.days))
    bot = create_player(bot_of_id: @member.id, persona_name: "Bot", visibility: "private")
    claim_bonus_days(bot, 1)
    members = figure(:active_members)[:sub]
    create_player(bot_of_id: @other.id, persona_name: "Bot 2", visibility: "private")

    assert_equal({ count: 2, last_week: 1, sub: members }, figure(:active_members))
  end
end
