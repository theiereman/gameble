require "test_helper"
require "support/game_packs"
require_relative "../../accounts/test/support/player_records"

# A newcomer who joins through a player's invite link is recorded as that
# player's referral; their first opened capsule earns the referrer a reward
# capsule, three a week at most.
class Game::ReferralTest < ActiveSupport::TestCase
  include GamePacks
  include PlayerRecords

  setup do
    @referrer = accounts_players(:player)
    @now = Time.utc(2026, 12, 16, 12, 0)
  end

  def record(referee, token: @referrer.token) = Game::RecordReferral.new.call(player: referee, referrer_token: token)
  def reward_packs = Game::Pack.reward.where(player_id: @referrer.id)

  def newcomer(number)
    stranger(number).tap { create_pack(it) }
  end

  def refer_and_open(referee)
    record(referee).value!
    Game::OpenPack.new.call(player: referee).value!
  end

  test "a newcomer is recorded once, and opening their first capsule gives the referrer one reward capsule" do
    travel_to(@now) do
      referee = newcomer(1)
      assert_difference -> { game_events(referee, Game::ReferralRecorded).size }, 1 do
        refer_and_open(referee)
      end
      assert_equal :already_referred, record(referee).failure

      assert_equal 1, reward_packs.count
      assert_equal Game::Pack::SIZE, reward_packs.sole.card_season_ids.size
      assert_equal 1, Game::ReferralProgress.call(@referrer, now: @now).earned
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

  test "the referrer earns three capsules a week; the fourth referral of the week is settled without one" do
    travel_to(@now) do
      4.times { refer_and_open(newcomer(it + 1)) }
    end

    assert_equal 3, reward_packs.count
    assert_equal 4, Game::Referral.where(referrer_id: @referrer.id).where.not(settled_at: nil).count

    travel_to(@now + 7.days) do
      refer_and_open(newcomer(5))
    end
    assert_equal 4, reward_packs.count
  end

  test "a deleted referee still counts towards the referrer's week" do
    travel_to(@now) do
      referee = newcomer(1)
      refer_and_open(referee)
      Game::ReleasePlayer.new.call(player: referee).value!

      assert_equal 1, Game::ReferralProgress.call(@referrer, now: @now).earned
    end
  end
end
