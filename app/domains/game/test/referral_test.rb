require "test_helper"
require "support/game_packs"
require_relative "../../accounts/test/support/player_records"

# A newcomer who joins through a player's invite link is recorded as that
# player's referral; their first opened capsule earns the referrer a referral
# capsule, which waits to be collected, three a week at most.
class Game::ReferralTest < ActiveSupport::TestCase
  include GamePacks
  include PlayerRecords

  setup do
    @referrer = accounts_players(:player)
    @now = Time.utc(2026, 12, 16, 12, 0)
  end

  def record(referee, token: @referrer.token) = Game::RecordReferral.new.call(player: referee, referrer_token: token)
  def progress(now: @now) = Game::ReferralProgress.call(@referrer, now:)
  def special_reserve = Game::Reserve.counts(@referrer.id).special

  def newcomer(number)
    stranger(number).tap { create_pack(it) }
  end

  def refer_and_open(referee)
    record(referee).value!
    Game::OpenPack.new.call(player: referee).value!
  end

  test "a newcomer is recorded once, and opening their first capsule leaves one capsule waiting, outside the special reserve" do
    travel_to(@now) do
      referee = newcomer(1)
      assert_no_difference -> { special_reserve } do
        assert_difference -> { game_events(referee, Game::ReferralRecorded).size }, 1 do
          refer_and_open(referee)
        end
      end
      assert_equal :already_referred, record(referee).failure

      assert_equal [ 1, 1 ], [ progress.earned, progress.waiting ]
    end
  end

  test "a player who has opened a capsule, joined long ago, or follows their own link is not a referral" do
    travel_to(@now) do
      opened = newcomer(1)
      Game::OpenPack.new.call(player: opened).value!
      veteran = newcomer(2)
      veteran.update_columns(created_at: @now - 2.days)

      assert_equal :not_a_newcomer, record(opened).failure
      assert_equal :not_a_newcomer, record(veteran).failure
      assert_equal :own_link, record(@referrer).failure
      assert_equal :unknown_player, record(newcomer(3), token: accounts_players(:banned).token).failure
    end
    assert_equal 0, Game::Referral.count
  end

  test "the referrer earns three capsules a week; the fourth referral of the week is settled and nothing more waits" do
    travel_to(@now) do
      4.times { refer_and_open(newcomer(it + 1)) }
    end

    assert_equal [ 3, 3 ], [ progress.earned, progress.waiting ]
    assert_equal 4, Game::Referral.where(referrer_id: @referrer.id).where.not(settled_at: nil).count

    travel_to(@now + 7.days) do
      refer_and_open(newcomer(5))
      assert_equal [ 1, 4 ], [ progress(now: Time.current).earned, progress(now: Time.current).waiting ]
    end
  end

  test "the week's gauge counts the capsules earned, collected or not" do
    travel_to(@now) do
      refer_and_open(newcomer(1))
      Game::CollectReferralCapsules.new.call(player: @referrer).value!
      refer_and_open(newcomer(2))

      assert_equal [ 2, 1 ], [ progress.earned, progress.waiting ]
    end
  end

  test "a capsule earned five weeks ago still waits, outside this week's gauge" do
    travel_to(@now) { refer_and_open(newcomer(1)) }

    travel_to(@now + 5.weeks) do
      assert_equal [ 0, 1 ], [ progress(now: Time.current).earned, progress(now: Time.current).waiting ]
    end
  end

  test "a deleted referee still counts towards the referrer's week" do
    travel_to(@now) do
      referee = newcomer(1)
      refer_and_open(referee)
      Game::ReleasePlayer.new.call(player: referee).value!

      assert_equal 1, progress.earned
    end
  end
end
