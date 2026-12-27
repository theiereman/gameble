require "test_helper"

class Game::FortuneBreakdownTest < ActiveSupport::TestCase
  setup { @player = accounts_players(:player) }

  def standing(packs:, cards: {}, actual: 0, expected: 0.0, variance: 0.0)
    Game::FortuneStanding::Standing.new(period: :all_time, index: 0, z_score: 0.0, rank: nil, ranked_count: 0, privileged: false,
      packs:, cards:, actual_points: actual, expected_points: expected, variance:)
  end

  def breakdown(**figures) = Game::FortuneBreakdown.call(@player, standing(**figures))

  test "each rarity and each kind of capsule is a multiplication, and the Pixel capsules take what is left of the average" do
    detail = breakdown(packs: { "regular" => 4, "duel" => 0, "pixel" => 1 }, cards: { 1 => 9, 4 => 2 }, expected: 29.2)

    assert_equal [ [ 4, 40 ], [ 1, 0 ] ], detail.card_lines.map { [ it.tier, it.total ] }
    assert_equal %w[regular pixel], detail.pack_lines.map(&:kind)
    assert_in_delta 11.7, detail.pack_lines.first.total
    assert_in_delta 17.5, detail.pack_lines.last.total
  end

  test "a kind of capsule gives the chances its average comes from, and the usual range is one spread around it" do
    detail = breakdown(packs: { "bonus" => 2 }, expected: 23.4, variance: 100.0)

    assert_equal [ [ 70.0, 2, 1 ], [ 24.0, 3, 5 ], [ 5.0, 4, 20 ], [ 1.0, 5, 100 ] ], detail.pack_lines.sole.card_chances
    assert_equal 3, detail.pack_lines.sole.size
    assert_in_delta 13.4, detail.usual_low
    assert_in_delta 33.4, detail.usual_high
  end

  test "the daily mission capsules keep their own line, chances and average" do
    line = breakdown(packs: { "daily_mission" => 2 }, expected: 13.08).pack_lines.sole

    assert_equal [ "daily_mission", 2, 3 ], [ line.kind, line.count, line.size ]
    assert_equal [ [ 80.0, 2, 1 ], [ 18.0, 3, 5 ], [ 1.9, 4, 20 ], [ 0.1, 5, 100 ] ], line.card_chances
    assert_in_delta 13.08, line.total
  end

  test "the referral capsules are counted on their own line, with the chances of a quota capsule" do
    detail = breakdown(packs: { "reward" => 1, "referral" => 2 })
    lines = detail.pack_lines.index_by(&:kind)

    assert_equal [ 1, 2 ], [ lines["reward"].count, lines["referral"].count ]
    assert_equal lines["reward"].card_chances, lines["referral"].card_chances
    assert_equal [ lines["reward"].size, lines["reward"].guaranteed_tier ], [ lines["referral"].size, lines["referral"].guaranteed_tier ]
    assert_in_delta 2 * lines["reward"].total, lines["referral"].total
  end

  test "the weekly mission capsules have their own line beside the daily ones, with the chances of a war capsule" do
    detail = breakdown(packs: { "war" => 1, "daily_mission" => 2, "weekly_mission" => 1 })
    lines = detail.pack_lines.index_by(&:kind)

    assert_equal %w[war daily_mission weekly_mission], detail.pack_lines.map(&:kind)
    assert_equal [ 1, 3 ], [ lines["weekly_mission"].count, lines["weekly_mission"].size ]
    assert_equal lines["war"].card_chances, lines["weekly_mission"].card_chances
    assert_in_delta lines["war"].total, lines["weekly_mission"].total
  end
end
