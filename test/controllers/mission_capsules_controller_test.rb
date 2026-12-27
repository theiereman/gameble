require "test_helper"
require_relative "../support/counting_rate_limit"
require_relative "../support/game_packs"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/holdings"
require_relative "../../app/domains/game/test/support/mission_records"

# The hub's Missions panel in each of its states, and the collection of a mission's capsule from it.
class MissionCapsulesControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include CountingRateLimit
  include GamePacks
  include Holdings
  include MissionRecords
  include SteamSignIn

  KEYS = %w[capsules daily_pixel practice_duel].freeze

  setup do
    @player = accounts_players(:player)
    open_on(mission_day(*KEYS))
    sign_in(@player)
  end

  def open_on(day)
    @day = day
    travel_to(day.in_time_zone("UTC") + 12.hours + 58.minutes)
  end

  def open_on_a_wednesday(weekly_mission) = open_on(mission_week(weekly_mission) + 2)
  def monday = @day.beginning_of_week(:monday)

  def section(name) = "#missions [data-missions-section=#{name}]"
  def line(key) = "#missions li[data-mission-line=#{key}]"
  def finish(*keys, day: @day) = keys.each { mission_completion!(@player, it, day:) }
  def collect_mission(key, day: @day) = Game::Missions::CollectCapsule.new.call(player: @player, mission: key, period_start: day).value!

  def finish_and_collect(*keys, day: @day)
    finish(*keys, day:)
    keys.each { collect_mission(it, day:) }
  end

  def collect_daily_capsule = Game::CollectDailyBonus.new.call(player: @player).value!
  def stream(target) = "turbo-stream[action=replace][target=#{target}] template"

  def stream_collection(key, day: @day, locale: :en)
    post mission_capsule_path(day: day.iso8601, mission: key, locale:), as: :turbo_stream
    assert_response :success
    assert_equal Mime[:turbo_stream], response.media_type
  end

  def assert_toast(tone, message)
    assert_select "turbo-stream[action=append][target=toasts] template .toast.toast--#{tone} .toast__message", message
  end

  test "a day that begins: the daily capsule to collect and the three missions counting, in both languages" do
    open_capsules!(@player, 12, on: @day)
    dealt = mission_keys_on(@day)
    copy = {
      fr: [ "Missions du jour", "11 h 02", "Temps restant", "Capsule du jour",
            { "capsules" => "Ouvrir 20 capsules", "daily_pixel" => "Jouer au Daily Pixel", "practice_duel" => "Terminer un entraînement" }, "Récupérer" ],
      en: [ "Today's missions", "11 h 02", "Time left", "Daily capsule",
            { "capsules" => "Open 20 capsules", "daily_pixel" => "Play the Daily Pixel", "practice_duel" => "Finish a practice duel" }, "Collect" ]
    }

    copy.each do |locale, (title, left, left_label, daily_capsule, names, collect)|
      get home_path(locale:)

      assert_select ".hub__aside > section#missions.panel:first-child[aria-labelledby='missions-daily-title missions-weekly-title'] > [data-missions-section=daily]:first-child" do
        assert_select "h2#missions-daily-title.hub-section-title", title
        assert_select ".missions__time[data-controller='countdown listing-clock'][data-countdown-seconds-value='39720']" do
          assert_select ".visually-hidden", left_label
          assert_select "[data-listing-clock-target=label]", left
        end
        assert_equal [ daily_capsule, *names.values_at(*dealt) ], css_select("#{section("daily")} .missions__name").map { it.text.strip }
        assert_equal dealt.map { it == "capsules" ? "12 / 20" : "0 / 1" }, css_select("#{section("daily")} .missions__figure").map { it.text.strip }
        assert_select "button.button", collect
        assert_select ".hub-fold, .missions__check, [style]", 0
      end
    end
  end

  test "a finished mission shows its button, named after it, and a collected one its check and its muted name" do
    finish("capsules", "daily_pixel")
    collect_mission("daily_pixel")

    { fr: [ "Récupérer", "Récupérer la capsule\u202F: Ouvrir 20 capsules", "Récupérée" ],
      en: [ "Collect", "Collect the capsule: Open 20 capsules", "Collected" ] }.each do |locale, (collect, spoken, collected)|
      get home_path(locale:)

      button = css_select("#{line("capsules")} form[action='/#{locale}/missions/#{@day}/capsules'][method=post] button").sole
      assert_equal [ collect, spoken ], [ button.text.strip, button["aria-label"] ]
      assert_select "#{line("capsules")} .missions__figure", 0
      assert_select "#{line("daily_pixel")}.missions__line--collected" do
        assert_select "svg.missions__check"
        assert_select ".visually-hidden", collected
        assert_select ".button, .missions__figure", 0
      end
    end
  end

  test "every capsule of the day collected folds its section alone behind its head, with its check and the time left" do
    finish_and_collect(*KEYS)
    collect_daily_capsule

    get home_path(locale: :fr)

    assert_select "#missions .missions__section.missions__section--done[data-hub-fold-region] .missions__head" do
      assert_select "button.hub-fold[aria-expanded=false][data-controller=hub-fold]" do
        assert_select "svg.hub-done-icon + svg.hub-fold__chevron"
        assert_select ".visually-hidden", /Missions du jour/
      end
      assert_select "[data-listing-clock-target=label]", "11 h 02"
    end
    assert_select "#missions .missions__line--collected", 4
    assert_select "#{section("daily")} .button, #{section("daily")} .missions__figure", 0
    assert_select "#{section("weekly")}:not(.missions__section--done) .missions__figure", 2
    assert_select "#{section("weekly")} .hub-fold", 0
  end

  test "the week's section shows its two missions counting and the days left, under the day's, in both languages" do
    copy = {
      fr: [ "Missions de la semaine", "4 j 11 h", "Ouvrir 350 capsules",
            { "weekly_friends" => "Échanger avec 3 amis", "weekly_duels" => "Terminer 5 duels" } ],
      en: [ "This week's missions", "4 d 11 h", "Open 350 capsules",
            { "weekly_friends" => "Trade with 3 friends", "weekly_duels" => "Finish 5 duels" } ]
    }

    { "weekly_friends" => "0 / 3", "weekly_duels" => "0 / 5" }.each do |turning, figure|
      open_on_a_wednesday(turning)
      open_capsules!(@player, 134, on: monday)

      copy.each do |locale, (title, left, capsules, names)|
        get home_path(locale:)

        assert_select "#missions > [data-missions-section=daily] + [data-missions-section=weekly][data-hub-fold-region]" do
          assert_select "h2#missions-weekly-title.hub-section-title", title
          assert_select ".missions__time[data-controller=listing-clock] [data-listing-clock-target=label]", left
          assert_equal [ capsules, names.fetch(turning) ], css_select("#{section("weekly")} .missions__name").map { it.text.strip }
          assert_equal [ "134 / 350", figure ], css_select("#{section("weekly")} .missions__figure").map { it.text.strip }
          assert_select ".button, .hub-fold, .missions__check, [style]", 0
        end
      end
    end
  end

  test "a finished weekly mission is collected from its line by its Monday, and joins the reserve like a mission capsule" do
    open_on_a_wednesday("weekly_friends")
    finish("weekly_friends", day: monday)

    get home_path(locale: :fr)
    button = css_select("#{line("weekly_friends")} form[action='/fr/missions/#{monday}/weekly_friends'][method=post] button").sole
    assert_equal [ "Récupérer", "Récupérer la capsule\u202F: Échanger avec 3 amis" ], [ button.text.strip, button["aria-label"] ]

    assert_difference(-> { mission_pack_count(@player) }, 1) { stream_collection("weekly_friends", day: monday, locale: :fr) }

    marked = css_select("#{stream("missions")} [data-bonus-arc-collected]").sole
    assert_equal "weekly_friends", marked["data-mission-line"]
    assert_select "#{stream("missions")} #{line("weekly_friends")}.missions__line--collected"
    assert_select "#{stream("packs-chip")} .packs-chip__special-count", "1"
    assert_toast :notice, "Une capsule de mission rejoint votre réserve."
  end

  test "both weekly capsules collected fold the week's section alone" do
    open_on_a_wednesday("weekly_friends")
    finish_and_collect("weekly_capsules", "weekly_friends", day: monday)

    get home_path(locale: :fr)

    assert_select "#{section("weekly")}.missions__section--done .missions__head" do
      assert_select "button.hub-fold[aria-expanded=false] .visually-hidden", /Missions de la semaine/
      assert_select "[data-listing-clock-target=label]", "4 j 11 h"
    end
    assert_select "#{section("weekly")} .missions__line--collected", 2
    assert_select "#{section("daily")}:not(.missions__section--done) .button", "Récupérer"
    assert_select "#{section("daily")} .hub-fold", 0
  end

  test "last week's capsule can no longer be collected, and the week's own keeps its button" do
    open_on_a_wednesday("weekly_friends")
    finish("weekly_capsules", day: monday - 7)
    finish("weekly_capsules", day: monday)

    assert_no_difference(-> { mission_pack_count(@player) }) { stream_collection("weekly_capsules", day: monday - 7, locale: :fr) }

    assert_toast :alert, "Cette mission n'est plus en cours."
    assert_select "#{stream("missions")} #{line("weekly_capsules")} form[action='/fr/missions/#{monday}/weekly_capsules'] button", "Récupérer"
  end

  test "the week's \"i\" names its own bubble, with the guarantee and the four odds of its draw" do
    { fr: [ "Chances de la capsule des missions de la semaine", "Mission de la semaine", "Une Épique ou mieux garantie", %w[70% 24% 5,88% 0,12%] ],
      en: [ "Weekly mission capsule odds", "Weekly mission", "One Epic or better guaranteed", %w[70% 24% 5.88% 0.12%] ] }.each do |locale, (label, title, guarantee, percents)|
      get home_path(locale:)

      button = css_select("#{section("weekly")} button.help-button[data-tip-content=weekly-mission-odds][aria-describedby=weekly-mission-odds]").sole
      assert_equal label, button["aria-label"]
      assert_select "#missions #weekly-mission-odds[hidden]" do
        assert_select ".kicker", title
        assert_select ".missions__guarantee", guarantee
        assert_equal percents, css_select("#weekly-mission-odds .goal-odds__percent").map { it.text.gsub(/[[:space:]]/, "") }
      end
    end
  end

  test "the \"i\" names a bubble with the capsule's four odds, those of its draw" do
    { fr: [ "Chances de la capsule de mission", "Capsule de mission", %w[80% 18% 1,9% 0,1%] ],
      en: [ "Mission capsule odds", "Mission capsule", %w[80% 18% 1.9% 0.1%] ] }.each do |locale, (label, title, percents)|
      get home_path(locale:)

      assert_equal label, css_select("#missions button.help-button[data-tip-content=mission-odds][aria-describedby=mission-odds]").sole["aria-label"]
      assert_select "#missions #mission-odds[hidden]" do
        assert_select ".kicker", title
        assert_equal percents, css_select("#mission-odds .goal-odds__percent").map { it.text.gsub(/[[:space:]]/, "") }
        assert_equal Game::PackRules.call.daily_mission_odds.keys.map { I18n.t("catalog.rarity.#{Catalog::Rarity::TIERS.fetch(it)}", locale:) },
          css_select("#mission-odds .goal-odds__name").map { it.text.strip }
      end
    end
  end

  test "the buttons are secondary until the showcase holds a card, then primary, and stay so in the answer to a collection" do
    finish("capsules", "daily_pixel")

    get home_path(locale: :en)
    assert_select "#missions .button.button--secondary", 3
    assert_select "#missions .button--primary", 0
    stream_collection("capsules")
    assert_select "#{stream("missions")} .button.button--secondary", 2

    hold(@player, catalog_card_seasons(:portal_one).id, gained_at: 1.hour.ago)
    get home_path(locale: :en)
    assert_select "#missions .button.button--primary", 2
    stream_collection("daily_pixel")
    assert_select "#{stream("missions")} .button.button--primary", 1
  end

  test "from Turbo, a collection answers with the panel marked for the flight, the chip, menu 01, the showcase's action and a toast" do
    finish("capsules")

    assert_difference(-> { mission_pack_count(@player) }, 1) { stream_collection("capsules", locale: :fr) }

    marked = css_select("#{stream("missions")} [data-bonus-arc-collected]").sole
    assert_equal "capsules", marked["data-mission-line"]
    assert_equal 1, JSON.parse(marked["data-bonus-arc-bank"])["special"]
    assert_select "#{stream("missions")} #{line("capsules")}.missions__line--collected"
    assert_select "#{stream("packs-chip")} .packs-chip__special-count", "1"
    assert_select "#{stream("hub-menu-booster")} .menu-item__badge--special", "1"
    assert_select "#{stream("hub-showcase-actions")} #hub-showcase-actions"
    assert_select "turbo-stream[target=bell-daily], turbo-stream[target=booster-daily]", 0
    assert_toast :notice, "Une capsule de mission rejoint votre réserve."
  end

  test "without Turbo, a collection leads back to the hub with its message" do
    finish("capsules")

    post mission_capsule_path(day: @day.iso8601, mission: "capsules", locale: :en)

    assert_redirected_to home_path(locale: :en)
    assert_response :see_other
    assert_equal "A mission capsule joins your reserve.", flash[:notice]
    assert_equal 1, mission_pack_count(@player)
  end

  test "a mission finished while the player was away waits on the hub with its button, and no notice" do
    open_capsules!(@player, 20, on: @day)
    record_missions(and_run: PlayerStreamJob) { record_mission(@player, "capsules") }
    assert_equal 1, mission_completion_count(@player)

    get home_path(locale: :fr)

    assert_select "#toasts .toast__title", text: "Mission accomplie", count: 0
    assert_select "#{line("capsules")} button", "Récupérer"
  end

  test "each refusal gives nothing and says why, in both languages" do
    finish("daily_pixel")
    collect_mission("daily_pixel")

    {
      [ "capsules", @day ] => [ "Cette mission n'est pas encore terminée.", "This mission is not finished yet." ],
      [ "daily_pixel", @day ] => [ "Vous avez déjà récupéré cette capsule de mission.", "You have already collected this mission capsule." ],
      [ "nothing", @day ] => [ "Cette mission n'est plus en cours.", "This mission is no longer running." ]
    }.each do |(key, day), (french, english)|
      { fr: french, en: english }.each do |locale, message|
        assert_no_difference(-> { pack_count(@player) }) { stream_collection(key, day:, locale:) }

        assert_toast :alert, message
        assert_select "[data-bonus-arc-collected]", 0
      end
    end

    assert_no_difference(-> { pack_count(@player) }) { post "/en/missions/2026-13-45/capsules" }
    assert_equal "This mission is no longer running.", flash[:alert]
  end

  test "yesterday's line pressed after midnight is refused, and today's same mission keeps its button" do
    open_on(mission_day("capsules", days: 2))
    finish("capsules")
    travel(1.day)
    finish("capsules", day: @day + 1)

    stream_collection("capsules", locale: :fr)

    assert_toast :alert, "Cette mission n'est plus en cours."
    assert_equal 0, mission_pack_count(@player)
    assert_select "#{stream("missions")} #{line("capsules")} form[action='/fr/missions/#{@day + 1}/capsules'] button", "Récupérer"
  end

  test "with no season published, the collection is refused, its button stays and the daily capsule has neither button nor check" do
    finish("capsules")
    catalog_seasons(:one).update_columns(status: "draft", published_at: nil)

    { fr: "Aucune saison de cartes n'est ouverte. Revenez plus tard pour votre capsule de mission.",
      en: "No card season is open. Come back later for your mission capsule." }.each do |locale, message|
      stream_collection("capsules", locale:)

      assert_toast :alert, message
      assert_select "#{stream("missions")} #{line("capsules")} .button"
      assert_select "#{stream("missions")} #{line("daily_capsule")}" do
        assert_select ".missions__name"
        assert_select ".button, .missions__check", 0
      end
    end
    assert_equal 0, mission_pack_count(@player)
  end

  test "a visitor's collection is sent away and gives nothing" do
    finish("capsules")
    delete session_path

    assert_no_difference(-> { pack_count }) { post mission_capsule_path(day: @day.iso8601, mission: "capsules", locale: :en) }

    assert_redirected_to home_path(locale: :en)
  end

  test "more than 5 collections a minute by one player are sent back with their own message" do
    with_counting_rate_limit(MissionCapsulesController) do
      5.times do
        post mission_capsule_path(day: @day.iso8601, mission: "capsules", locale: :en)
        assert_equal "This mission is not finished yet.", flash[:alert]
      end

      post mission_capsule_path(day: @day.iso8601, mission: "capsules", locale: :en)
    end

    assert_redirected_to home_path(locale: :en)
    assert_equal "Too many attempts in a minute. Try again in a moment.", flash[:alert]
  end

  test "the panel with two capsules to collect, one, none and all collected is captured for the browser tests" do
    finish("capsules")
    capture_panel "missions_two_left"
    collect_daily_capsule
    capture_panel "missions_one_left"
    collect_mission("capsules")
    capture_panel "missions_none_left"
    finish("daily_pixel", "practice_duel")
    %w[daily_pixel practice_duel].each { collect_mission(it) }
    capture_panel "missions_done"
  end

  test "the panel with a capsule left in each section, in the week's only, and in none is captured for the browser tests" do
    collect_daily_capsule
    finish_and_collect("daily_pixel", "practice_duel")
    finish("capsules")
    finish("weekly_capsules", day: monday)
    capture_panel "missions_both_sections"
    collect_mission("capsules")
    capture_panel "missions_week_left"
    collect_mission("weekly_capsules", day: monday)
    finish_and_collect(*week_mission_keys_on(monday).without("weekly_capsules"), day: monday)
    capture_panel "missions_all_done"
  end

  def capture_panel(name)
    get home_path(locale: :en)
    assert_html_fixture name, "#missions"
  end
end
