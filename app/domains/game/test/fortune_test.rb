require "test_helper"
require "support/game_packs"

class Game::FortuneTest < ActiveSupport::TestCase
  include GamePacks

  MONDAY = Time.utc(2026, 10, 26)

  setup { @player = accounts_players(:player) }

  def ids(*names) = names.map { catalog_card_seasons(it).id }

  def open(idempotency_key: nil) = Game::OpenPack.new.call(player: @player, idempotency_key:).value!

  def tally(week_start = nil) = Game::Fortune.find_by!(player_id: @player.id, week_start:)

  def compared(fortune)
    fortune.attributes.except("id", "created_at", "updated_at").transform_values { it.is_a?(Float) ? it.round(9) : it }
  end

  test "an opened pack adds its cards' points, duplicates included, to the all-time and the week's tallies" do
    create_pack(@player, cards: ids(:legendary_card_one, :portal_one, :common_card_one, :portal_one, :common_card_one), available_at: MONDAY)

    travel_to(MONDAY + 3.hours) { open }

    [ tally, tally(MONDAY.to_date) ].each do |fortune|
      assert_equal 1, fortune.regular_packs
      assert_equal [ 0, 0 ], [ fortune.bonus_packs, fortune.reward_packs ]
      assert_equal({ 1 => 2, 2 => 0, 3 => 0, 4 => 2, 5 => 1 }, fortune.cards_by_tier)
      assert_equal 140, fortune.actual_points
      assert_in_delta 2.925, fortune.expected_points, 1e-9
      assert_in_delta 42.613875, fortune.variance, 1e-9
      assert_in_delta (140 - 2.925) / Math.sqrt(42.613875), fortune.z_score, 1e-9
    end
  end

  test "the packs of each kind add up, each with what its kind promises" do
    create_pack(@player, cards: ids(*[ :common_card_one ] * 5), available_at: 3.minutes.ago)
    create_pack(@player, kind: :bonus, cards: ids(:uncommon_card_one, :rare_card_one, :rare_card_one), available_at: 2.minutes.ago)
    2.times { open }

    fortune = tally
    assert_equal({ "regular" => 1, "bonus" => 1, "reward" => 0, "duel" => 0, "pixel" => 0, "war" => 0, "daily_mission" => 0, "weekly_mission" => 0, "referral" => 0 }, fortune.packs_by_kind)
    assert_equal 11, fortune.actual_points
    assert_in_delta 2.925 + 11.7, fortune.expected_points, 1e-9
    assert_in_delta 42.613875 + 334.47, fortune.variance, 1e-9
  end

  test "a duel capsule counts in its own column with what a daily capsule promises, as an opening and as a rebuild" do
    create_pack(@player, kind: :duel, cards: ids(:uncommon_card_one, :rare_card_one, :rare_card_one), available_at: 2.minutes.ago)
    open

    fortune = tally
    assert_equal({ "regular" => 0, "bonus" => 0, "reward" => 0, "duel" => 1, "pixel" => 0, "war" => 0, "daily_mission" => 0, "weekly_mission" => 0, "referral" => 0 }, fortune.packs_by_kind)
    assert_equal 11, fortune.actual_points
    assert_in_delta Game::LuckOdds.of(:bonus).points, fortune.expected_points, 1e-9
    assert_in_delta Game::LuckOdds.of(:bonus).variance, fortune.variance, 1e-9

    summed = compared(fortune)
    Game::BackfillFortunesJob.perform_now
    assert_equal 0, Game::BackfillFortunesJob.players_out_of_tally
    assert_equal summed, compared(tally)
    assert_equal 1, Game::FortuneBoard.summary(:all_time).packs_opened
  end

  test "a war capsule counts in its own column with what a reward pack promises over its three cards" do
    create_pack(@player, kind: :war, cards: ids(:uncommon_card_one, :rare_card_one, :legendary_card_one), available_at: 2.minutes.ago)
    open

    fortune = tally
    assert_equal({ "regular" => 0, "bonus" => 0, "reward" => 0, "duel" => 0, "pixel" => 0, "war" => 1, "daily_mission" => 0, "weekly_mission" => 0, "referral" => 0 }, fortune.packs_by_kind)
    assert_equal 106, fortune.actual_points
    assert_in_delta Game::LuckOdds.of(:war).points, fortune.expected_points, 1e-9
    assert_in_delta Game::LuckOdds.of(:war).variance, fortune.variance, 1e-9
  end

  test "two daily mission capsules count in their own column with their own average, as openings and as a rebuild" do
    2.times { create_pack(@player, kind: :daily_mission, cards: ids(:uncommon_card_one, :uncommon_card_one, :rare_card_one), available_at: 2.minutes.ago) }
    2.times { open }

    fortune = tally
    assert_equal({ "regular" => 0, "bonus" => 0, "reward" => 0, "duel" => 0, "pixel" => 0, "war" => 0, "daily_mission" => 2, "weekly_mission" => 0, "referral" => 0 }, fortune.packs_by_kind)
    assert_equal 14, fortune.actual_points
    assert_in_delta 2 * Game::LuckOdds.of(:daily_mission).points, fortune.expected_points, 1e-9
    assert_in_delta 2 * Game::LuckOdds.of(:daily_mission).variance, fortune.variance, 1e-9

    summed = compared(fortune)
    Game::BackfillFortunesJob.perform_now
    assert_equal 0, Game::BackfillFortunesJob.players_out_of_tally
    assert_equal summed, compared(tally)
  end

  test "a weekly mission capsule counts apart from the daily ones with its own average, as an opening and as a rebuild" do
    create_pack(@player, kind: :weekly_mission, cards: ids(:uncommon_card_one, :uncommon_card_one, :portal_one), available_at: 3.minutes.ago)
    create_pack(@player, kind: :daily_mission, cards: ids(:uncommon_card_one, :uncommon_card_one, :rare_card_one), available_at: 2.minutes.ago)
    2.times { open }

    fortune = tally
    assert_equal [ 1, 1 ], fortune.packs_by_kind.values_at("weekly_mission", "daily_mission")
    assert_equal 29, fortune.actual_points
    expected = %i[weekly_mission daily_mission].map { Game::LuckOdds.of(it) }
    assert_in_delta expected.sum(&:points), fortune.expected_points, 1e-9
    assert_in_delta expected.sum(&:variance), fortune.variance, 1e-9

    summed = compared(fortune)
    Game::BackfillFortunesJob.perform_now
    assert_equal 0, Game::BackfillFortunesJob.players_out_of_tally
    assert_equal summed, compared(tally)
  end

  test "a pixel capsule counts in its own column with the standard odds as the default, as an opening and as a rebuild" do
    create_pack(@player, kind: :pixel, cards: ids(:uncommon_card_one, :rare_card_one, :rare_card_one), available_at: 2.minutes.ago)
    open

    fortune = tally
    assert_equal({ "regular" => 0, "bonus" => 0, "reward" => 0, "duel" => 0, "pixel" => 1, "war" => 0, "daily_mission" => 0, "weekly_mission" => 0, "referral" => 0 }, fortune.packs_by_kind)
    assert_equal 11, fortune.actual_points
    assert_in_delta Game::LuckOdds.table(Game::DrawOdds::REGULAR, 3).points, fortune.expected_points, 1e-9

    summed = compared(fortune)
    Game::BackfillFortunesJob.perform_now
    assert_equal 0, Game::BackfillFortunesJob.players_out_of_tally
    assert_equal summed, compared(tally)
    assert_equal 1, Game::FortuneBoard.summary(:all_time).packs_opened
  end

  test "a pack of every kind is opened and counted once, and the fortune has a column for each kind" do
    Game::Pack.kinds.each_key.with_index do |kind, index|
      create_pack(@player, kind:, cards: ids(*[ :common_card_one ] * (%w[regular referral].include?(kind) ? 5 : 3)), available_at: (10 - index).minutes.ago)
    end
    Game::Pack.kinds.size.times { open }

    assert_equal Game::Pack.kinds.keys, Game::Fortune::PACK_COLUMNS.keys
    assert_equal Game::Pack.kinds.keys.to_h { [ it, 1 ] }, tally.packs_by_kind
  end

  test "a replayed opening counts once" do
    create_pack(@player, cards: ids(*[ :rare_card_one ] * 5))
    key = SecureRandom.uuid

    2.times { open(idempotency_key: key) }

    assert_equal [ 1, 25 ], [ tally.regular_packs, tally.actual_points ]
  end

  test "each week has its own tally, and the next one starts empty on Monday at midnight UTC" do
    create_pack(@player, cards: ids(*[ :rare_card_one ] * 5), available_at: MONDAY - 1.day)
    create_pack(@player, cards: ids(*[ :uncommon_card_one ] * 5), available_at: MONDAY - 1.day)

    travel_to(MONDAY - 1.second) { open }
    travel_to(MONDAY) do
      assert_equal 0, Game::Fortune.week_of(Time.current).count
      open
    end

    assert_equal [ 1, 25 ], [ tally(MONDAY.to_date - 7).regular_packs, tally(MONDAY.to_date - 7).actual_points ]
    assert_equal [ 1, 5 ], [ tally(MONDAY.to_date).regular_packs, tally(MONDAY.to_date).actual_points ]
    assert_equal [ 2, 30 ], [ tally.regular_packs, tally.actual_points ]
  end

  test "the backfill rebuilds from the opened packs exactly what the openings summed, and reruns idempotently" do
    create_pack(@player, cards: ids(:legendary_card_one, :portal_one, :common_card_one, :portal_one, :common_card_one), available_at: MONDAY - 9.days)
    create_pack(@player, kind: :bonus, cards: ids(:uncommon_card_one, :rare_card_one, :rare_card_one), available_at: MONDAY - 9.days)
    create_pack(@player, kind: :reward, cards: ids(*[ :portal_one ] * 5), available_at: MONDAY - 9.days)
    create_pack(@player, cards: ids(*[ :rare_card_one ] * 5), available_at: MONDAY)
    travel_to(MONDAY - 8.days) { 2.times { open } }
    travel_to(MONDAY + 1.hour) { 2.times { open } }
    summed = Game::Fortune.where(player_id: @player.id).order(:week_start).map { compared(it) }

    Game::Fortune.where(player_id: @player.id).delete_all
    assert_equal 1, Game::BackfillFortunesJob.players_out_of_tally
    2.times { Game::BackfillFortunesJob.perform_now }

    assert_equal summed, Game::Fortune.where(player_id: @player.id).order(:week_start).map { compared(it) }
    assert_equal 3, summed.size
    assert_equal 0, Game::BackfillFortunesJob.players_out_of_tally
  end

  test "the tenth pack after nine without a Rare is expected to hold the first session's guarantee" do
    9.times { create_pack(@player, cards: ids(*[ :common_card_one ] * 5), opened_at: MONDAY) }
    create_pack(@player, cards: ids(*[ :rare_card_one ] * 5), opened_at: MONDAY)

    Game::Fortune.rebuild(@player.id, MONDAY)

    regular, guaranteed = Game::LuckOdds.of(:regular), Game::LuckOdds.of(:regular_with_guarantee)
    assert_in_delta regular.points * 9 + guaranteed.points, tally.expected_points, 1e-6
    assert_in_delta regular.variance * 9 + guaranteed.variance, tally.variance, 1e-6
    assert_equal 10, tally.regular_packs
  end

  test "a Rare among the first nine packs leaves every pack at the ordinary expectation" do
    8.times { create_pack(@player, cards: ids(*[ :common_card_one ] * 5), opened_at: MONDAY) }
    2.times { create_pack(@player, cards: ids(*[ :rare_card_one ] * 5), opened_at: MONDAY) }

    Game::Fortune.rebuild(@player.id, MONDAY)

    assert_in_delta Game::LuckOdds.of(:regular).points * 10, tally.expected_points, 1e-6
  end

  test "a released player's tallies go with their packs" do
    create_pack(@player)
    open

    Game::ReleasePlayer.new.call(player: @player).value!

    assert_not Game::Fortune.exists?(player_id: @player.id)
  end
end
