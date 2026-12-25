require "test_helper"
require_relative "../support/counting_rate_limit"
require_relative "../support/game_packs"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/daily_bonuses"
require_relative "../../app/domains/game/test/support/weekly_goals"

# The daily capsule's line in the hub's Missions panel and its collection: end to
# end, the result page of a bonus pack, and every refusal.
class DailyBonusesControllerTest < ActionDispatch::IntegrationTest
  include CountingRateLimit
  include GamePacks
  include SteamSignIn
  include DailyBonuses
  include WeeklyGoals

  setup do
    @player = accounts_players(:player)
  end

  def reserve_badge(kind = :standard)
    css_select("#hub-menu-booster .menu-item__badge--#{kind}").sole.text
  end

  DAILY_LINE = "#missions [data-mission-line=daily_capsule]".freeze

  def panel
    css_select("#missions")
  end

  test "a player collects the bonus from the hub: one more pack, the line collected, refused again that day, back the next" do
    now = Time.utc(2026, 10, 2, 22, 0)
    travel_to(now) do
      Game::FillBank.new.call(player: @player).value!
      Game::OpenPack.new.call(player: @player).value!
    end
    sign_in(@player)

    travel_to(now) do
      get home_path(locale: :en)
      assert_equal "9", reserve_badge
      assert_select "#{DAILY_LINE} .missions__name", "Daily capsule"
      assert_select "#{DAILY_LINE} form[action='/en/daily-bonus'][method=post] button[aria-label='Collect the capsule: Daily capsule']", "Collect"

      post daily_bonus_path(locale: :en)

      assert_redirected_to home_path(locale: :en)
      assert_response :see_other
      assert_equal "A capsule joins your reserve. The next one will be ready on 2026-10-03 00:00 UTC.", flash[:notice]
      follow_redirect!
      assert_equal "9", reserve_badge
      assert_equal "1", reserve_badge(:special)
      assert_select "#{DAILY_LINE}.missions__line--collected .visually-hidden", "Collected"
      assert_select "#{DAILY_LINE} form, #{DAILY_LINE} button", 0

      post daily_bonus_path(locale: :en)

      assert_redirected_to home_path(locale: :en)
      assert_equal "You have already collected today's capsule. The next one will be ready on 2026-10-03 00:00 UTC.", flash[:alert]
      assert_equal 1, daily_bonus_claim_count(@player)
    end

    travel_to(Time.utc(2026, 10, 3, 0, 0, 1)) do
      get home_path(locale: :en)
      assert_equal 1, panel.size
      assert_select "#{DAILY_LINE}:not(.missions__line--collected) form button", "Collect"
    end
  end

  def stream_post(**params)
    post daily_bonus_path(locale: :en), params:, as: :turbo_stream
    assert_response :success
    assert_equal Mime[:turbo_stream], response.media_type
  end

  test "from Turbo, the claim answers in Turbo Stream: the line collected and marked for the arc, the chip, menu 01 and a toast" do
    now = Time.utc(2026, 10, 2, 22, 0)
    travel_to(now) do
      Game::FillBank.new.call(player: @player).value!
      Game::OpenPack.new.call(player: @player).value!
    end
    sign_in(@player)

    travel_to(now) do
      assert_difference -> { daily_bonus_claim_count }, 1 do
        stream_post
      end

      assert_select "turbo-stream[action=replace][target=missions] template" do
        assert_select "#{DAILY_LINE}.missions__line--collected[data-bonus-arc-collected]"
        bank = JSON.parse(css_select("[data-bonus-arc-collected]").sole["data-bonus-arc-bank"])
        assert_equal({ "available" => 9, "special" => 1, "reserveFull" => false, "nextAvailableAt" => "2026-10-02T22:10:00Z", "serverTime" => "2026-10-02T22:00:00Z" }, bank)
      end
      assert_select "turbo-stream[action=replace][target=packs-chip] template div#packs-chip .packs-chip__count", "9"
      assert_select "turbo-stream[action=replace][target=packs-chip] template div#packs-chip .packs-chip__special-count", "1"
      assert_select "turbo-stream[action=replace][target=hub-menu-booster] template li#hub-menu-booster .menu-item__badge--standard", "9"
      assert_select "turbo-stream[action=replace][target=hub-menu-booster] template li#hub-menu-booster .menu-item__badge--special", "1"
      assert_select "turbo-stream[action=replace][target=hub-showcase-actions] template #hub-showcase-actions"
      assert_select "turbo-stream[action=remove][target=bell-daily]"
      assert_select "turbo-stream[action=append][target=toasts] template .toast.toast--notice .toast__message",
        "A capsule joins your reserve. The next one will be ready on 2026-10-03 00:00 UTC."
      assert_select "turbo-stream[action=append][target=toasts] template .toast__message time[datetime='2026-10-03T00:00:00Z'][data-controller=local-time]"
    end
  end

  test "from Turbo, a second claim the same day is refused in Turbo Stream: the collected line without the arc, an alert toast" do
    sign_in(@player)
    stream_post
    assert_equal 1, daily_bonus_claim_count

    assert_no_difference -> { pack_count } do
      stream_post
    end

    assert_select "turbo-stream[action=replace][target=missions] template #{DAILY_LINE}.missions__line--collected"
    assert_select "[data-bonus-arc-collected]", false
    next_day = Game::BankSummary.next_bonus_at.utc
    assert_select "turbo-stream[action=append][target=toasts] template .toast.toast--alert .toast__message",
      I18n.t("errors.game.already_collected", locale: :en, time: next_day.strftime("%Y-%m-%d %H:%M UTC"))
    assert_select "turbo-stream[action=append][target=toasts] template .toast__message time[datetime='#{next_day.iso8601}']"
    assert_equal 1, daily_bonus_claim_count
  end

  test "from Turbo, a claim at a full standard reserve succeeds: the capsule joins the special reserve" do
    Game::FillBank.new.call(player: @player).value!
    sign_in(@player)

    assert_difference -> { pack_count }, 1 do
      stream_post
    end

    assert_select "turbo-stream[action=replace][target=missions] template #{DAILY_LINE}.missions__line--collected[data-bonus-arc-collected]"
    assert_select "turbo-stream[action=replace][target=packs-chip] template div#packs-chip .packs-chip__next--full", "Reserve full"
    assert_select "turbo-stream[action=replace][target=packs-chip] template div#packs-chip .packs-chip__special-count", "1"
    assert_equal 1, daily_bonus_claim_count
  end

  def earn_goal_reward
    week = week_of(Time.current) - 7
    weekly_goal!(week_start: week, total: 200, target: 200)
    weekly_contribution!(@player, week_start: week, openings: 1)
    Game::GrantGoalReward.new.call(player: @player, week_start: week).value!
  end

  test "from Turbo, a bonus never touches the goal reward's claim slot" do
    earn_goal_reward
    Game::FillBank.new.call(player: @player).value!
    2.times { Game::OpenPack.new.call(player: @player).value! }
    sign_in(@player)

    stream_post

    assert_select "turbo-stream[target=goal-reward]", false
  end

  test "with a full standard reserve, the line stays ready and a collection succeeds" do
    Game::FillBank.new.call(player: @player).value!
    sign_in(@player)

    get home_path(locale: :en)
    assert_select "#{DAILY_LINE} form button", "Collect"

    assert_difference -> { pack_count }, 1 do
      post daily_bonus_path(locale: :fr)
    end

    assert_redirected_to home_path(locale: :fr)
    assert_equal 1, daily_bonus_claim_count
  end

  test "a visitor sees no panel, and a visitor's POST is refused with the sign-in message; nothing written" do
    get home_path(locale: :en)
    assert_empty panel

    assert_no_difference -> { pack_count } do
      assert_no_difference -> { daily_bonus_claim_count } do
        post daily_bonus_path(locale: :en)
      end
    end

    assert_redirected_to home_path(locale: :en)
    assert_nil flash[:alert]
  end

  test "with no season published, the line keeps neither button nor check, and a collection is refused with its message" do
    catalog_seasons(:one).update_columns(status: "draft", published_at: nil)
    sign_in(@player)

    get home_path(locale: :fr)
    assert_select "#{DAILY_LINE}:not(.missions__line--collected) .missions__name", "Capsule du jour"
    assert_select "#{DAILY_LINE} button, #{DAILY_LINE} .missions__check", 0

    post daily_bonus_path(locale: :fr)

    assert_redirected_to home_path(locale: :fr)
    assert_equal I18n.t("errors.game.no_season", locale: :fr), flash[:alert]
    assert_equal 0, daily_bonus_claim_count
  end

  test "more than 5 collections a minute by one player are sent back with their own message" do
    sign_in(@player)
    with_counting_rate_limit(DailyBonusesController) do
      5.times do
        post daily_bonus_path(locale: :en)
        assert_response :see_other
        assert_not_equal I18n.t("daily_bonuses.create.throttled", locale: :en), flash[:alert]
      end

      post daily_bonus_path(locale: :en)
    end

    assert_redirected_to home_path(locale: :en)
    assert_equal I18n.t("daily_bonuses.create.throttled", locale: :en), flash[:alert]
  end

  test "an opened bonus pack's page is titled the daily bonus and shows its three cards" do
    sign_in(@player)
    post daily_bonus_path(locale: :en)
    bonus = sole_bonus_pack(@player)
    bonus.update_columns(available_at: 1.year.ago)
    post packs_path(locale: :en)

    assert_redirected_to "/en/packs/#{bonus.token}"
    follow_redirect!
    assert_select "h1", "Your daily capsule"
    assert_select ".pack-result__card .card.card--m", 3

    get pack_path(bonus.token, locale: :fr)
    assert_select "h1", "Votre capsule du jour"
    assert_select ".pack-result__card .card.card--m", 3
  end
end
