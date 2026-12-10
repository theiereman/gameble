require "test_helper"
require_relative "../../support/market_core_handlers"
require_relative "../../support/game_packs"
require_relative "../../support/more_achievement_scenario"
require_relative "../../../app/domains/game/test/support/game_internals"
require_relative "../../../app/domains/game/test/support/feed_entries"
require_relative "../../../app/domains/market/test/support/market_wallets"
require_relative "../../../app/domains/market/test/support/market_archive"

class Game::MoreAchievementsMarketTest < ActiveSupport::TestCase
  include MarketCoreHandlers
  include ActiveJob::TestHelper
  include GamePacks
  include MoreAchievementScenario
  include GameInternals
  include FeedEntries
  include MarketWallets
  include MarketArchive

  test "PiCoins held add the coins committed to bids to the available ones" do
    assert_equal 0, metric(:picoins_held)

    create_wallet!(@player, available: 40_000, committed: 10_000)
    create_wallet!(@other, available: 49_999)

    assert_equal 50_000, metric(:picoins_held)
    assert_equal :picoins_50k, grant(:picoins_50k).value!.key
    assert_equal :not_reached, grant(:picoins_50k, @other).failure
  end

  test "an accepted invitation re-checks both friends; the showcase, the Archives and custom sets re-check their player" do
    handle_achievements(Game::InvitationAccepted.new(data: { invitation_id: 1, sender_id: @player.id, recipient_id: @other.id }))
    assert_equal [ @player.id, @other.id ], grant_jobs

    [ Game::ShowcaseCardAdded, Game::ShowcaseCardRemoved, Game::CustomSetCreated, Game::CustomSetEdited ].each do |event|
      clear_enqueued_jobs
      handle_achievements(event.new(data: { player_id: @player.id }))
      assert_equal [ @player.id ], grant_jobs, event.name
    end

    clear_enqueued_jobs
    market_core_handler(:achievements).call(Game::Market::CardsEntrusted.new(data: { player_id: @player.id }))
    assert_equal [ @player.id ], grant_jobs
  end

  test "cards entrusted add up every deposit of the player's, never someone else's" do
    common, rare = fixture_tier_ids.values_at(0, 2)
    add_deposits!(@player, { common => 60, rare => 30 }, at: NOW)
    add_deposits!(@player, { common => 10 }, at: NOW)
    add_deposits!(@other, { common => 99 }, at: NOW)

    assert_equal 100, metric(:cards_entrusted)
    assert_equal :entrusted_100, grant(:entrusted_100).value!.key
    assert_equal :not_reached, grant(:entrusted_100, @other).failure
  end

  test "the deploy backfill grants what history already meets, without a toast" do
    verdict_entry!(@player, week_start: weeks_ago(1), now: NOW)
    make_friends(@player, @other)

    assert_no_enqueued_jobs(only: PlayerStreamJob) { backfill_achievements! }

    assert_includes unlocked_achievements, "employee_of_the_week"
  end
end
