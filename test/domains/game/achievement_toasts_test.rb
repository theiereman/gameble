require "test_helper"
require_relative "../../support/game_packs"
require_relative "../../support/rake_tasks"
require_relative "../../support/achievement_scenario"
require_relative "../../support/backfill_scenario"
require_relative "../../../app/domains/game/test/support/pack_reads"
require_relative "../../../app/domains/game/test/support/game_internals"

class Game::AchievementToastsTest < ActiveSupport::TestCase
  include ActionCable::TestHelper
  include ActiveJob::TestHelper
  include GamePacks
  include AchievementScenario
  include PackReads
  include GameInternals

  def toasts(player, locale) = broadcasts(PlayerStream.name(player, locale)).map { ActiveSupport::JSON.decode(it) }

  test "collecting the daily bonus grants Leave Request Denied on the seventh day, toasted in each locale" do
    today = daily_bonus_day
    claim_days((1..6).map { today - it })
    assert_empty unlocked

    perform_enqueued_jobs { Game::CollectDailyBonus.new.call(player: @player).value! }

    assert_includes unlocked, "leave_request_denied"
    assert_equal 1, toasts(@player, :fr).count { it.include?("Demande de congé refusée") }
    assert_equal 1, toasts(@player, :en).count { it.include?("Leave Request Denied") }
  end

  test "revealing the tenth capsule with Reveal all grants Streamlined Opening Procedure with a toast in each locale" do
    reveal_modes(%w[all] * 9 + [ nil ])
    assert_empty unlocked

    token = latest_opened_pack_token(@player)
    perform_enqueued_jobs { Game::RecordReveal.new.call(player: @player, token:, mode: "all").value! }

    assert_includes unlocked, "streamlined_opening_procedure"
    assert_equal 1, toasts(@player, :fr).count { it.include?("ouverture simplifiée") }
    assert_equal 1, toasts(@player, :en).count { it.include?("Streamlined Opening Procedure") }
  end

  test "a first opening unlocks the first booster once, toasted to the player's stream only" do
    open_with_jobs([ @common ] * 5)

    assert_equal %w[first_booster packaging_irregularity excellence_in_mediocrity diversified_portfolio], unlocked
    assert_equal unlocked.map { { player_id: @player.id, achievement: it } }, unlock_events.map(&:data)
    toasts = broadcasts(PlayerStream.name(@player, :fr)).map { ActiveSupport::JSON.decode(it) }
    assert_equal 4, toasts.size
    assert toasts.all? { it.include?("Succès débloqué") }
    assert_equal 1, toasts.count { it.include?("Première acquisition approuvée") }
    assert_equal 4, broadcasts(PlayerStream.name(@player, :en)).count { it.include?("Achievement unlocked") }
    assert_no_broadcasts PlayerStream.name(@other, :fr)
  end
end

class Game::BackfillAchievementsToastsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include GamePacks
  include RakeTasks
  include BackfillScenario
  include GameInternals

  test "players in good standing get what they met, silently, once however often it runs" do
    assert_no_enqueued_jobs(only: PlayerStreamJob) do
      2.times { backfill_achievements! }
    end

    assert_equal expected, unlocked
    events = Rails.configuration.event_store.read.of_type(Game::AchievementUnlocked).to_a
    assert_equal 9, events.size
    assert events.all? { it.data[:retroactive] }
  end
end
