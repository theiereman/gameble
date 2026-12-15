require "test_helper"
require "support/catalog_seeds"
require_relative "../../catalog/test/support/card_seasons"
require_relative "../../catalog/test/support/catalog_cards"
require_relative "../../catalog/test/support/pixel_step_records"
require_relative "../../catalog/test/support/season_records"
require_relative "support/daily_pixel_records"

class Game::CollectDailyPixelCapsuleTest < ActiveSupport::TestCase
  include CatalogSeeds
  include CardSeasons
  include CatalogCards
  include SeasonRecords
  include PixelStepRecords
  include DailyPixelRecords

  NOW = Time.utc(2026, 12, 15, 9, 0)

  setup do
    @player = accounts_players(:player)
    @puzzle = Game::DailyPixel::Draw.new.call(date: NOW.to_date).value!
  end

  def won_play!(date = NOW.to_date, odds: { "5" => 10_000 })
    puzzle = Game::DailyPixel::Draw.new.call(date:).value!
    daily_pixel_play!(puzzle, @player, attempts: 1, found: true).tap { it.update!(capsule_odds: odds) }
  end

  def collect(at = NOW, player: @player) = Game::DailyPixel::CollectCapsule.new.call(player:, now: at)
  def capsules = Game::Pack.where(player_id: @player.id, kind: "pixel")
  def events = Rails.configuration.event_store.read.of_type(Game::DailyPixelCapsuleCollected).to_a

  test "a won capsule is collected into a pixel pack drawn at the stored odds, available now, and linked to its play" do
    play = won_play!

    result = collect

    assert result.success?
    pack = capsules.sole
    assert_equal pack, result.value!
    assert_equal [ 3, NOW, nil, Game::DrawPool.current.season_id ], [ pack.card_season_ids.size, pack.available_at, pack.opened_at, pack.season_id ]
    assert_equal [ 5 ] * 3, Catalog::CardSeasonTiers.call(pack.card_season_ids).values_at(*pack.card_season_ids)
    assert_equal pack.id, play.reload.capsule_pack_id
    assert_equal({ "5" => 10_000 }, play.capsule_odds)
  end

  test "the collection publishes one event with the player and the pack" do
    won_play!

    pack = collect.value!

    assert_equal [ { player_id: @player.id, pack_id: pack.id } ], events.map(&:data)
  end

  test "a second call finds nothing to collect and creates nothing more" do
    won_play!
    assert collect.success?

    assert_no_difference -> { Game::Pack.count + events.size } do
      assert_equal :nothing_to_collect, collect.failure
    end
  end

  test "a player with no won capsule, or a lost game, has nothing to collect" do
    assert_equal :nothing_to_collect, collect.failure
    daily_pixel_play!(@puzzle, @player, attempts: 5, found: false)

    assert_equal :nothing_to_collect, collect.failure
    assert_empty events
  end

  test "the oldest uncollected capsule goes first, whatever its day" do
    older = won_play!(NOW.to_date - 2, odds: { "5" => 10_000 })
    newer = won_play!(NOW.to_date, odds: { "3" => 10_000 })
    older.update_columns(finished_at: NOW - 2.days)

    first = collect.value!
    assert_equal first.id, older.reload.capsule_pack_id
    assert_nil newer.reload.capsule_pack_id
    second = collect.value!
    assert_equal second.id, newer.reload.capsule_pack_id
    assert_equal :nothing_to_collect, collect.failure
  end

  test "another player's capsule is not collected" do
    won_play!

    assert_equal :nothing_to_collect, collect(player: accounts_players(:moderator)).failure
    assert_equal 0, Game::Pack.where(kind: "pixel").count
  end

  test "without an open season nothing is collected" do
    play = won_play!
    catalog_seasons(:one).update_columns(status: "draft", published_at: nil)

    assert_equal :no_season, collect.failure
    assert_nil play.reload.capsule_pack_id
    assert_empty events
  end

  test "the fortune counts the collected capsule at its stored odds" do
    won_play!
    collect

    Game::OpenPack.new.call(player: @player).value!
    fortune = Game::Fortune.find_by!(player_id: @player.id, week_start: nil)

    assert_equal 1, fortune.pixel_packs
    assert_in_delta Game::LuckOdds.table({ 5 => 10_000 }, 3).points, fortune.expected_points, 1e-9
  end

  test "an uncollected capsule leaves the odds by pack empty" do
    won_play!

    assert_equal({}, Game::PixelPlay.odds_by_pack(Game::Pack.where(player_id: @player.id).to_a))
    pack = collect.value!
    assert_equal({ pack.id => { 5 => 10_000 } }, Game::PixelPlay.odds_by_pack([ pack ]))
  end
end
