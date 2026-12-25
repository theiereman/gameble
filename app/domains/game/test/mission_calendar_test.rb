require "test_helper"
require_relative "support/mission_records"

# The missions of a day come from its date alone: the whole list, shuffled lap after lap and dealt three a day.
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

  test "two players get the same three missions, and so does the same day asked again" do
    now = Time.utc(2026, 12, 25, 15)
    keys = %i[player moderator player].map do |name|
      player = accounts_players(name)
      Game::Missions::Panel.call(player, bank: Game::BankSummary.call(player, now:), now:).lines.map(&:key)
    end

    assert_equal [ keys_on(Date.new(2026, 12, 25)) ], keys.uniq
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
end
