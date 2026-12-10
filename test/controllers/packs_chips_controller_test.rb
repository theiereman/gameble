require "test_helper"
require_relative "../support/game_packs"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/play_rows"

class PacksChipsControllerTest < ActionDispatch::IntegrationTest
  include GamePacks
  include SteamSignIn
  include PlayRows

  setup do
    @player = accounts_players(:player)
  end

  CHIP = "turbo-stream[action=replace][target=packs-chip] template".freeze

  def get_chip(locale: :en)
    get packs_chip_path(locale:), as: :turbo_stream
    assert_response :success
    assert_equal Mime[:turbo_stream], response.media_type
  end

  test "the chip counting down to a booster a few seconds away is captured for the browser tests" do
    travel_to Time.utc(2026, 10, 2, 14, 22)
    create_pack(@player)
    create_pack(@player, available_at: 5.seconds.from_now)
    sign_in(@player)

    get card_path(locale: :en, slug: "portal")

    assert_select "#packs-chip [data-countdown-refresh-value=false][data-countdown-seconds-value='5']"
    assert_html_fixture "packs_chip", "#packs-chip"
  end

  test "a player's refresh answers the chip alone with the new count and countdown, writing nothing" do
    now = Time.utc(2026, 10, 2, 14, 22)
    travel_to(now) do
      create_pack(@player, available_at: now)
      create_pack(@player, available_at: now + 10.minutes)
    end
    sign_in(@player)

    travel_to(now) do
      assert_no_difference -> { pack_count } do
        get_chip
      end
    end

    assert_select "#{CHIP} div#packs-chip .packs-chip__count", "1"
    assert_select "#{CHIP} .packs-chip__next [data-countdown-target=clock]", "10:00"
    assert_select "#{CHIP} .packs-chip__next[data-countdown-total-value='600'] .packs-chip__fill [data-countdown-target=segment]"
    assert_select "#{CHIP} .packs-chip__fill .gauge__segment--lit", false
    assert_select "#{CHIP} .packs-chip__next .visually-hidden", "Next capsule: 2026-10-02 14:32 UTC"

    refresh = css_select("#{CHIP} .packs-chip__next[data-controller=countdown]").sole
    assert_equal "600", refresh["data-countdown-seconds-value"]
    assert_equal "false", refresh["data-countdown-refresh-value"]
    assert_equal "/en/packs-chip", refresh["data-countdown-refresh-url-value"]
  end

  test "from the booster screen, the refresh answers its static reserve chip with the countdown and the timer it follows" do
    now = Time.utc(2026, 10, 2, 14, 22)
    travel_to(now) { create_pack(@player, available_at: now + 10.minutes) }
    sign_in(@player)

    travel_to(now) { get packs_chip_path(locale: :en, reserve: true), as: :turbo_stream }

    assert_response :success
    assert_select "turbo-stream[target=packs-chip]", false
    chip = "turbo-stream[action=replace][target=reserve-chip] template div#reserve-chip[data-reserve-chip-full-value=false]"
    assert_select "#{chip}[data-reserve-chip-next-value='2026-10-02T14:32:00Z'] div.packs-chip--static .packs-chip__count", "0"
    assert_select "#{chip} .packs-chip__next [data-countdown-target=clock]", "10:00"
    assert_equal "/en/packs-chip?reserve=true", css_select("#{chip} .packs-chip__next").sole["data-countdown-refresh-url-value"]
  end

  test "the chip reads in the request's locale, and follows it on the next refresh" do
    now = Time.utc(2026, 10, 2, 9, 0)
    travel_to(now) { create_pack(@player, available_at: now + 5.minutes) }
    sign_in(@player)

    travel_to(now) do
      get_chip(locale: :fr)

      assert_select "#{CHIP} .packs-chip__next [aria-hidden=true]", text: /\+1 dans\s+05:00/
      assert_select "#{CHIP} .packs-chip__next .visually-hidden", "Prochaine capsule\u202F: 2026-10-02 09:05 UTC"
      assert_equal "/fr/packs-chip", css_select("#{CHIP} .packs-chip__next[data-controller=countdown]").sole["data-countdown-refresh-url-value"]
    end
  end

  test "a visitor is sent to the landing" do
    get packs_chip_path(locale: :en)

    assert_redirected_to home_path(locale: :en)
    assert_nil flash[:alert]
  end
end
