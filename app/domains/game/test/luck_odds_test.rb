require "test_helper"

class Game::LuckOddsTest < ActiveSupport::TestCase
  test "a card scores by rarity: nothing for a Common, a hundred for a Legendary" do
    assert_equal [ 0, 1, 5, 20, 100 ], (1..5).map { Game::LuckOdds.points(it) }
  end

  test "a standard pack and a daily bonus pack promise the points of their independent cards" do
    regular = Game::LuckOdds.of(:regular)
    bonus = Game::LuckOdds.of("bonus")

    assert_in_delta 2.925, regular.points, 1e-9
    assert_in_delta 42.613875, regular.variance, 1e-9
    assert_in_delta 11.7, bonus.points, 1e-9
    assert_in_delta 334.47, bonus.variance, 1e-9
  end

  test "a duel capsule promises what a daily bonus pack does" do
    assert_equal Game::LuckOdds.of(:bonus), Game::LuckOdds.of("duel")
    assert_equal Game::DrawOdds::BONUS, Game::DrawOdds::DUEL
    assert_equal Game::Pack::BONUS_SIZE, Game::Pack::DUEL_SIZE
  end

  test "a pixel capsule defaults to the standard odds over its three cards, and any table gives its own expectation" do
    assert_equal Game::LuckOdds.table(Game::DrawOdds::REGULAR, Game::Pack::PIXEL_SIZE), Game::LuckOdds.of(:pixel)
    assert_in_delta 2.925 / 5 * 3, Game::LuckOdds.of("pixel").points, 1e-9

    top = Game::LuckOdds.table(Game::DrawOdds::PIXEL_TOP, 3)
    assert_in_delta 3 * (0.65 * 1 + 0.25 * 5 + 0.07 * 20 + 0.03 * 100), top.points, 1e-9
    assert_operator top.points, :>, Game::LuckOdds.of(:pixel).points
  end

  test "a daily mission capsule promises three cards at its own odds, never a Common" do
    odds = { 2 => 8_000, 3 => 1_800, 4 => 190, 5 => 10 }

    assert_equal odds, Game::DrawOdds::DAILY_MISSION
    assert_equal Game::DrawOdds::TOTAL, odds.values.sum
    assert_equal odds, Game::PackRules.call.daily_mission_odds
    assert_in_delta 3 * (0.8 * 1 + 0.18 * 5 + 0.019 * 20 + 0.001 * 100), Game::LuckOdds.of(:daily_mission).points, 1e-9
  end

  test "a referral capsule promises what a quota capsule does" do
    assert_equal Game::LuckOdds.of(:reward), Game::LuckOdds.of(:referral)
  end

  test "a reward pack's expectation counts its guaranteed Epic or better, as the draw itself does" do
    pool = Game::DrawPool::Snapshot.new(key: nil, season_id: nil, tiers: (1..5).to_h { [ it, [ it ] ] }, tier_by_id: (1..5).to_h { [ it, it ] })
    random = Random.new(261)
    scores = Array.new(60_000) { Game::RewardDraw.cards(pool:, random:).sum { Game::LuckOdds.points(it) } }
    mean = scores.sum.fdiv(scores.size)
    variance = scores.sum { (it - mean)**2 }.fdiv(scores.size)
    reward = Game::LuckOdds.of(:reward)

    assert_in_delta 30.296, reward.points, 0.001
    assert_in_delta 151.93, reward.variance, 0.01
    assert_in_delta reward.points, mean, 0.25
    assert_in_delta reward.variance, variance, 8
  end

  test "a war capsule promises the reward odds and its guaranteed Epic or better over three cards, as the draw itself does" do
    pool = Game::DrawPool::Snapshot.new(key: nil, season_id: nil, tiers: (1..5).to_h { [ it, [ it ] ] }, tier_by_id: (1..5).to_h { [ it, it ] })
    random = Random.new(263)
    scores = Array.new(60_000) do
      Game::RewardDraw.cards(pool:, size: Game::Pack::WAR_SIZE, odds: Game::DrawOdds::WAR, random:).sum { Game::LuckOdds.points(it) }
    end
    mean = scores.sum.fdiv(scores.size)
    variance = scores.sum { (it - mean)**2 }.fdiv(scores.size)
    war = Game::LuckOdds.of(:war)

    assert_equal Game::DrawOdds::REWARD, Game::DrawOdds::WAR
    assert_in_delta war.points, mean, 0.25
    assert_in_delta war.variance, variance, 8
  end

  test "a weekly mission capsule promises what a war capsule does, guarantee included" do
    odds = { 2 => 7_000, 3 => 2_400, 4 => 588, 5 => 12 }

    assert_equal odds, Game::PackRules.call.weekly_mission_odds
    assert_equal Game::DrawOdds::TOTAL, odds.values.sum
    assert_equal Game::Pack::WAR_SIZE, Game::PackRules.call.weekly_mission_size
    assert_equal Game::LuckOdds.of(:war), Game::LuckOdds.of("weekly_mission")
  end

  { daily_mission: 264, weekly_mission: 265 }.each do |kind, seed|
    test "a #{kind} capsule is drawn at its published odds" do
      pool = Game::DrawPool::Snapshot.new(key: nil, season_id: nil, tiers: (1..5).to_h { [ it, [ it ] ] }, tier_by_id: (1..5).to_h { [ it, it ] })
      random = Random.new(seed)
      scores = Array.new(60_000) { Game::Missions::Capsules.cards(kind, pool:, random:).sum { Game::LuckOdds.points(it) } }
      mean = scores.sum.fdiv(scores.size)
      variance = scores.sum { (it - mean)**2 }.fdiv(scores.size)
      published = Game::LuckOdds.of(kind)

      assert_in_delta published.points, mean, 0.25
      assert_in_delta published.variance, variance, 8
    end
  end

  test "the tenth pack after nine without a Rare promises the first session's guarantee, as the draw itself does" do
    pool = Game::DrawPool::Snapshot.new(key: nil, season_id: nil, tiers: (1..5).to_h { [ it, [ it ] ] }, tier_by_id: (1..5).to_h { [ it, it ] })
    random = Random.new(262)
    rareless = Array.new(Game::FirstSessionGuarantee::PACK - 1) { Array.new(Game::Pack::SIZE, 1) }
    scores = Array.new(60_000) do
      tenth = Game::Draw.pack(odds: Game::DrawOdds::REGULAR, size: Game::Pack::SIZE, random:, pool:)
      Game::FirstSessionGuarantee.apply(rareless + [ tenth ], pool:, random:).last.sum { Game::LuckOdds.points(it) }
    end
    mean = scores.sum.fdiv(scores.size)
    variance = scores.sum { (it - mean)**2 }.fdiv(scores.size)
    guaranteed = Game::LuckOdds.of(:regular_with_guarantee)

    assert_in_delta 8.883113, guaranteed.points, 0.00001
    assert_in_delta 115.889017, guaranteed.variance, 0.00001
    assert_in_delta guaranteed.points, mean, 0.25
    assert_in_delta guaranteed.variance, variance, 15
  end
end
