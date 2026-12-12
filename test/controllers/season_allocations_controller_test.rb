require "test_helper"
require_relative "../support/counting_rate_limit"
require_relative "../support/second_season"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/achievement_records"
require_relative "../../app/domains/game/test/support/set_tiers"
require_relative "../../app/domains/game/test/support/cosmetics"
require_relative "../../app/domains/catalog/test/support/season_records"
require_relative "../../app/domains/game/test/support/service_grades"
require_relative "../../app/domains/game/test/support/friendships"

class SeasonAllocationsControllerTest < ActionDispatch::IntegrationTest
  include CountingRateLimit
  include SecondSeason
  include SteamSignIn
  include AchievementRecords
  include SetTiers
  include Cosmetics
  include SeasonRecords
  include ServiceGrades
  include Friendships

  setup do
    @player = accounts_players(:player)
    @season, @set = publish_second_season(@player)
  end

  def seen_season = player_state_values(@player, :allocation_seen_season)

  test "a visitor is sent to sign in and is never redirected to the screen" do
    get season_allocation_path(locale: :en)
    assert_response :redirect
    assert_no_match(/season-allocation\z/, response.location)

    get home_path(locale: :en)
    assert_response :success
  end

  test "the hub and the booster page lead a pending player to the screen" do
    sign_in(@player)

    get home_path(locale: :en)
    assert_redirected_to season_allocation_path(locale: :en)

    get booster_path(locale: :en)
    assert_redirected_to season_allocation_path(locale: :en)
  end

  test "the screen renders the title and the carried tiers in both locales, without ids or a sentence under the title" do
    sign_in(@player)

    get season_allocation_path(locale: :en)

    assert_response :success
    assert_select "h1", "ALLOCATION · SEASON 2"
    assert_select "h1#allocation-heading[autofocus][tabindex='-1']"
    assert_select ".allocation-section__title", text: "Your tiers in the next season"
    assert_select ".allocation-row", 3
    assert_select ".allocation__title + p", 0
    assert_no_match(/data-id|\bid="\d+"/, response.body)

    get season_allocation_path(locale: :fr)

    assert_select "h1", "ALLOCATION · SAISON 2"
    assert_select "button", text: "Continuer"
  end

  test "the screen shows the achievements earned in the ended season and omits the section when there are none" do
    sign_in(@player)
    get season_allocation_path(locale: :en)
    assert_select "#allocation-unlocked-heading", 0

    record_achievement!(@player, :first_booster, at: 1.day.ago, claimed: true)
    get season_allocation_path(locale: :fr)

    assert_select "#allocation-unlocked-heading", "Débloqué pendant la saison 1"
    assert_select ".allocation-row__name b", text: I18n.t("achievements.names.first_booster", locale: :fr)
  end

  test "the screen shows the card backs earned in the ended season, each with its picture, name, condition and date, and names no id" do
    republish_season!(1, published_at: 10.days.ago)
    @season.update!(published_at: 1.hour.ago)
    unlock_card_back!(@player, Game::CardBackCatalog.set_key("theme", "horror"), at: 3.days.ago)
    unlock_card_back!(@player, "centurion", at: 20.days.ago)
    sign_in(@player)

    get season_allocation_path(locale: :en)

    assert_select "#allocation-unlocked-heading", "Unlocked in season 1"
    assert_select ".allocation-row--back", 1
    assert_select ".allocation-row--back img[src*='back-theme-horror-m']", 1
    assert_select ".allocation-row--back .allocation-row__name b", text: /\S/
    assert_select ".allocation-row--back .allocation-row__how", text: /\ACollect half of the .+ set\.\z/
    assert_select ".allocation-row--back time", 1
    assert_no_match(/data-id|\bid="\d+"/, response.body)

    get season_allocation_path(locale: :fr)

    assert_select ".allocation-section__sub", text: /Dos de carte/
  end

  test "continuing marks the season seen and leads to the hub, which no longer redirects" do
    sign_in(@player)

    post season_allocation_path(locale: :en)

    assert_redirected_to home_path(locale: :en)
    assert_equal 2, seen_season
    get home_path(locale: :en)
    assert_response :success
    get season_allocation_path(locale: :en)
    assert_redirected_to home_path(locale: :en)
  end

  test "a player without an earlier card goes straight to the hub" do
    delete_holdings!(@player)
    sign_in(@player)

    get home_path(locale: :en)
    assert_response :success

    get season_allocation_path(locale: :en)
    assert_redirected_to home_path(locale: :en)
  end

  test "continuing is throttled per player and sends the thirty-first attempt back with an alert" do
    sign_in(@player)

    with_counting_rate_limit(SeasonAllocationsController) do
      30.times do
        post season_allocation_path(locale: :en)
        assert_not_equal I18n.t("season_allocations.create.throttled", locale: :en), flash[:alert]
      end

      post season_allocation_path(locale: :en)
    end

    assert_redirected_to season_allocation_path(locale: :en)
    assert_equal I18n.t("season_allocations.create.throttled", locale: :en), flash[:alert]
  end

  test "a failed marking keeps the screen and shows the alert" do
    sign_in(@player)
    failing = Object.new.tap { |operation| operation.define_singleton_method(:call) { |**| Dry::Monads::Failure(:unavailable) } }
    original = Game::MarkAllocationSeen.method(:new)
    Game::MarkAllocationSeen.define_singleton_method(:new) { |*| failing }
    begin
      post season_allocation_path(locale: :en)
    ensure
      Game::MarkAllocationSeen.define_singleton_method(:new, original)
    end

    assert_redirected_to season_allocation_path(locale: :en)
    assert_equal 1, seen_season
    assert_equal I18n.t("season_allocations.create.failed", locale: :en), flash[:alert]
  end

  test "a player without a state row is led to the screen, which renders, and continuing creates the row" do
    sign_in(@player)
    delete_player_state!(@player)

    get season_allocation_path(locale: :en)
    assert_response :success
    assert_select ".allocation-row", 3

    post season_allocation_path(locale: :en)
    assert_redirected_to home_path(locale: :en)
    assert_equal 2, seen_season
  end

  test "only page navigations are led to the screen, not a Turbo Frame, a JSON read or a HEAD request" do
    sign_in(@player)

    get home_path(locale: :en), headers: { "Turbo-Frame" => "panel" }
    assert_response :success

    get booster_path(locale: :en, format: :json)
    assert_response :success

    head home_path(locale: :en)
    assert_response :success
  end

  test "continuing when nothing is pending changes nothing and leads to the hub" do
    delete_holdings!(@player)
    sign_in(@player)

    assert_no_difference -> { set_tier_count } do
      post season_allocation_path(locale: :en)
    end

    assert_redirected_to home_path(locale: :en)
  end

  test "the section of the ended season lists its tiers with no season mark or season count on a tier" do
    ended = Catalog::SeasonFacts.call.find_by!(number: 1)
    old_set = Catalog::SetFacts.call.find_by(season_id: ended.id) ||
      Catalog::SetFacts.call.find(insert_set_row!(season_id: ended.id, kind: "theme", key: "old", params: { "theme" => "old" }))
    now = Time.current
    insert_reached_tiers!([ { player_id: @player.id, set_id: old_set.id, tier: "bronze", held: 1, reached_by: "trade", reached_at: 1.day.ago, created_at: now, updated_at: now } ])
    sign_in(@player)

    get season_allocation_path(locale: :en)

    assert_select "#allocation-earned-heading", "Earned in season 1"
    assert_select "[aria-labelledby=allocation-earned-heading] .allocation-row", 1
    assert_select ".allocation-row [class*='season']", 0
    assert_select ".allocation-row", text: /\bseasons?\b/i, count: 0
  end

  test "the Executive Committee of the new season closes the screen, each service's holder or a vacant post, in both locales" do
    holder = accounts_players(:moderator)
    holder.update!(persona_name: "Max")
    nameless = accounts_players(:administrator)
    vacant_seats!(2)
    hand_seat!("archives", holder, season_number: 2)
    hand_seat!("exchanges", nameless, season_number: 2)
    hand_seat!("bourse", accounts_players(:banned), season_number: 2)
    seat!("strategy", 1, holder)
    sign_in(@player)

    get season_allocation_path(locale: :fr)

    assert_select "#allocation-committee-heading", "Comité de direction, saison 2"
    assert_select "section[aria-labelledby=allocation-received-heading] ~ section[aria-labelledby=allocation-committee-heading]"
    rows = css_select("[aria-labelledby=allocation-committee-heading] .allocation-row").map { it.text.squish }
    assert_equal [ "Max · Direction des Archives", "Joueur sans nom · Direction de la Bourse", "Joueur sans nom · Direction des échanges",
      "Poste vacant · Direction de l'Exploration", "Poste vacant · Direction de la Stratégie" ], rows

    get season_allocation_path(locale: :en)

    assert_select "#allocation-committee-heading", "Executive Committee, season 2"
    assert_select "[aria-labelledby=allocation-committee-heading] .allocation-row", text: "Vacant post · Director of Strategy"
  end

  test "a holder whose profile the member cannot see reads nameless, a public or befriended one by name, and the seat is never vacant" do
    private_holder = accounts_players(:moderator)
    private_holder.update!(persona_name: "Max", visibility: "private")
    friend = accounts_players(:administrator)
    friend.update!(persona_name: "Ada", visibility: "friends_only")
    make_friends(@player, friend)
    vacant_seats!(2)
    hand_seat!("archives", private_holder, season_number: 2)
    hand_seat!("bourse", friend, season_number: 2)
    sign_in(@player)

    get season_allocation_path(locale: :fr)

    rows = css_select("[aria-labelledby=allocation-committee-heading] .allocation-row").map { it.text.squish }
    assert_equal [ "Joueur sans nom · Direction des Archives", "Ada · Direction de la Bourse" ], rows.first(2)
    assert_no_match(/Max/, response.body)
  end

  test "the Executive Committee section is omitted while the new season has no seats" do
    seat!("archives", 1, @player)
    sign_in(@player)

    get season_allocation_path(locale: :fr)

    assert_select "#allocation-committee-heading", 0
  end
end
