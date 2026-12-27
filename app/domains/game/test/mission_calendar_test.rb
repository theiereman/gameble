require "test_helper"
require_relative "support/mission_records"

# The missions of a day or a week come from its date alone: a shuffled list dealt three a day, and a fixed alternation of weeks.
class Game::MissionCalendarTest < ActiveSupport::TestCase
  include MissionRecords

  BLOCKS = 200

  def lists = Game::Missions::Calendar::DAILY_LISTS
  def keys_on(date, lists: self.lists) = Game::Missions::Calendar.daily(date, lists:).map(&:key)

  test "in each block of seven days every mission comes three times, never twice a day, none back before the seven are out" do
    first_day, list = lists.min
    assert_equal 7, list.size

    BLOCKS.times do |block|
      days = Array.new(7) { |day| keys_on(first_day + block * 7 + day) }

      days.each { |keys| assert_equal 3, keys.uniq.size, "block #{block}: #{keys}" }
      assert_equal list.index_with(3), days.flatten.tally, "block #{block}"
      days.flatten.each_slice(7) { |lap| assert_equal list.sort, lap.sort, "block #{block}" }
    end
  end

  test "the order is shuffled: neither the list's own nor the same from one block to the next" do
    first_day, list = lists.min
    laps = Array.new(BLOCKS) { |block| Array.new(3) { |day| keys_on(first_day + block * 7 + day) }.flatten.first(7) }

    assert_not_equal list, laps.first
    assert_operator laps.uniq.size, :>, BLOCKS / 2
  end

  test "two players get the same missions, and so does the same day asked again" do
    now = Time.utc(2026, 12, 25, 15)
    keys = %i[player moderator player].map do |name|
      player = accounts_players(name)
      panel = Game::Missions::Panel.call(player, bank: Game::BankSummary.call(player, now:), now:)
      [ panel.day, panel.week ].map { |section| section.lines.map(&:key) }
    end

    assert_equal [ [ keys_on(Date.new(2026, 12, 25)), %w[weekly_capsules weekly_friends] ] ], keys.uniq
  end

  test "a later list leaves the days before its own first day as they were" do
    today = Date.new(2026, 12, 25)
    change = today + 10
    changed = lists.merge(change => %w[capsules sale trade])

    (lists.keys.min...change).each { |date| assert_equal keys_on(date), keys_on(date, lists: changed), date.to_s }
    assert_equal %w[capsules sale trade], keys_on(change, lists: changed).sort
  end

  test "there is no mission before the first list, and every listed mission is known" do
    assert_empty keys_on(lists.keys.min - 1)
    lists.each_value { |keys| assert_equal keys, keys.map { Game::Missions::Catalogue.fetch(it).key } }
  end

  test "every week asks for capsules, and the friends' and the duels' weeks take turns, before the first one and across the new year" do
    {
      Date.new(2026, 12, 7) => "weekly_friends", Date.new(2026, 12, 14) => "weekly_duels", Date.new(2026, 12, 21) => "weekly_friends",
      Date.new(2026, 12, 28) => "weekly_duels", Date.new(2027, 1, 4) => "weekly_friends", Date.new(2027, 1, 11) => "weekly_duels"
    }.each do |monday, turning|
      assert_equal [ "weekly_capsules", turning ], Game::Missions::Calendar.weekly(monday).map(&:key), monday.to_s
      assert_empty Game::Missions::Calendar.weekly(monday + 1), "#{monday} + 1"
    end
  end

  test "a time belongs to the week of its Monday, from midnight UTC to the last second of Sunday" do
    { Time.utc(2026, 12, 21) => Date.new(2026, 12, 21), Time.utc(2026, 12, 27, 23, 59, 59) => Date.new(2026, 12, 21),
      Time.utc(2026, 12, 28) => Date.new(2026, 12, 28) }.each do |time, monday|
      assert_equal monday, Game::Missions::Week.at(time).date, time.to_s
    end
  end
end
