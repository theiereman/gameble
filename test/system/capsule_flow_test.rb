require "application_system_test_case"
require_relative "../support/game_packs"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/pack_reads"

# The daily capsule collected on the capsule screen, then opened by the same
# button.
class CapsuleFlowTest < ApplicationSystemTestCase
  include ActiveJob::TestHelper
  include GamePacks
  include SteamSignIn
  include PackReads
  OPEN = "button.booster__open".freeze

  setup do
    @player = accounts_players(:player)
    mock_steam_sign_in(@player.steam_id)
  end

  teardown do
    reduce_motion(false)
  end

  def reduce_motion(on)
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-reduced-motion", value: on ? "reduce" : "" } ])
  end

  def sign_in_to_capsules
    sign_in_browser
    assert_current_path home_path(locale: :en)
    visit booster_path(locale: :en)
    assert_selector ".booster[data-layout]"
  end

  test "the daily capsule is collected on the capsule screen, then opened by the same button" do
    reduce_motion(true)
    create_pack(@player, opened_at: 1.minute.ago)
    sign_in_to_capsules
    assert_selector "#{OPEN}[data-open=empty]"

    within("#booster-daily") do
      assert_text "DAILY CAPSULE"
      assert_text "READY"
      click_on "Collect"
    end

    assert_no_selector ".booster-daily", wait: 10
    assert_selector ".toast", text: I18n.t("daily_bonuses.create.collected", locale: :en, time: "%{time}").partition("%{time}").first.strip
    assert_selector ".booster-reserves__tab[data-reserve=special][aria-selected=true]", wait: 10
    assert_selector ".booster[data-reserve=special][data-phase=sealed]"
    find("#{OPEN}[data-open=open]").click

    assert_selector ".booster-card[data-dealt]", count: bonus_pack_size, wait: 10
    eventually("the daily capsule should be opened") { opened_pack_count(@player, kind: "bonus") == 1 }
  end

  test "a daily capsule collected elsewhere reaches an open capsule screen without a reload" do
    reduce_motion(true)
    create_pack(@player, opened_at: 1.minute.ago)
    sign_in_to_capsules
    assert_selector "#{OPEN}[data-open=empty]"
    assert_selector "turbo-cable-stream-source[connected]", visible: :all
    page.execute_script("window.liveMark = true")

    Game::CollectDailyBonus.new.call(player: @player).value!
    perform_enqueued_jobs(only: PlayerStreamJob)

    assert_selector ".booster-reserves__tab[data-reserve=special][aria-selected=true]", wait: 10
    assert_selector ".booster[data-reserve=special][data-phase=sealed]"
    assert page.evaluate_script("window.liveMark === true")
  end
end
