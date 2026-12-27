require "test_helper"
require "support/game_packs"
require_relative "support/referral_records"

class Game::CollectReferralCapsulesTest < ActiveSupport::TestCase
  include GamePacks
  include ReferralRecords

  setup { @player = accounts_players(:player) }

  def waiting_capsule(earned_at: 1.hour.ago) = waiting_referral!(@player, earned_at:)

  def collect = Game::CollectReferralCapsules.new.call(player: @player)
  def waiting = Game::ReferralProgress.call(@player).waiting

  test "one collection puts every waiting capsule in the special reserve, five cards each, and announces them once" do
    referrals = [ waiting_capsule(earned_at: 5.weeks.ago), waiting_capsule ]

    packs = collect.value!

    assert_equal [ [ "referral", 5 ], [ "referral", 5 ] ], packs.map { [ it.kind, it.card_season_ids.size ] }
    assert packs.all? { Catalog::CardSeasonTiers.call(it.card_season_ids).values.max >= Game::RewardDraw::MIN_TIER }
    assert_equal 2, Game::Reserve.counts(@player.id).special
    assert_equal packs.map(&:id), referrals.map { it.reload.pack_id }
    assert_equal 0, waiting
    assert_equal [ { player_id: @player.id, pack_ids: packs.map(&:id) } ], game_events(@player, Game::ReferralCapsulesCollected).map(&:data)
  end

  test "with nothing waiting the collection is refused and adds no capsule" do
    waiting_capsule
    collect.value!

    assert_no_difference(-> { pack_count }) { assert_equal :referral_none_waiting, collect.failure }
  end

  test "with no published season the collection is refused and the capsule still waits" do
    waiting_capsule

    without_published_season { assert_equal :referral_no_season, collect.failure }

    assert_equal [ 1, 0 ], [ waiting, pack_count(@player) ]
  end
end
