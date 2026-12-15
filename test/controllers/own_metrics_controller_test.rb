require "test_helper"
require_relative "../support/active_titles"
require_relative "../support/singleton_stub"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/friendships"
require_relative "../../app/domains/game/test/support/achievement_records"

# The owner's metrics panel on their own page and on their own public page, and the
# public panel (post tile and track, no conditions) on everyone else's visible profile.
class OwnMetricsControllerTest < ActionDispatch::IntegrationTest
  include ActiveTitles
  include SingletonStub
  include SteamSignIn
  include Friendships
  include AchievementRecords

  setup do
    @owner = accounts_players(:player)
    @owner.update_columns(persona_name: "Lea")
    @other = accounts_players(:administrator)
    @week = current_week
  end

  def measure(grade: 3, service: "archives", figure: 160)
    wear_post(@owner, service:, grade:)
    Game::Services::KEYS.each do |key|
      thresholds!(key)
      standing!(@owner, key, figure: key == service ? figure : 30, percentile: key == service ? 80 : 40)
    end
  end

  def written_statements(&request)
    statements = []
    record = ->(*, payload) { statements << payload[:sql] if payload[:sql].match?(/\A\s*(INSERT|UPDATE|DELETE)\b/i) }
    ActiveSupport::Notifications.subscribed(record, "sql.active_record", &request)
    statements
  end

  def rival(name, persona, sets:)
    player = accounts_players(name)
    player.update_columns(persona_name: persona)
    claim_bonus_days(player, 1)
    give_grade!(player, "archives", 3)
    complete_sets(player, sets, reached_at: 1.hour.ago)
    player
  end

  def panel = css_select(".own-metrics").first

  def chart_path(service = "archives") = grand_inventory_path(locale: :fr, tab: "chart", anchor: "org-service-#{service}")

  test "the owner's Moi shows the post tile, the track and the next grade's two condition rows" do
    measure
    rival(:moderator, "Bo", sets: 5)
    complete_sets(@owner, 3, reached_at: 1.hour.ago)
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_response :success
    assert_select ".own-metrics .own-metrics__kicker", text: "Mes indicateurs"
    assert_select ".own-metrics__fresh", "Mis à jour cette nuit"
    assert_select ".own-metrics a.org-place[href=?]", chart_path do
      assert_select ".org-place__kicker", "Mon poste"
      assert_select ".org-place__kicker svg"
      assert_select ".org-place__title", "Archiviste"
      assert_select ".org-place__service", "Service des Archives · grade 3 sur 5"
      assert_equal [ "3", "2e" ], css_select(".org-place__value").map { it.text.strip }
      assert_select ".org-place__label", "sets complétés cette saison"
      assert_select ".org-place__label", "course au siège des Archives"
    end
    assert_select ".own-metrics__track > li", 6
    assert_select ".own-metrics__step--current .visually-hidden", "Grade 3, grade actuel"
    assert_select ".own-metrics__step:last-child .own-metrics__step-label", "Siège"
    assert_select ".own-metrics__next .own-metrics__kicker", "Vers Archiviste senior"
    assert_select ".own-metrics__count", "0 / 2"
    assert_select ".own-metrics__condition", 2
    assert_select ".own-metrics__condition:nth-child(1)" do
      assert_select ".own-metrics__condition-name", "Sets complétés"
      assert_select "svg.own-metrics__gauge[role=meter][aria-valuemin='0'][aria-valuemax='400'][aria-valuenow='160'][aria-valuetext='160 sur 400 requis']"
      assert_select ".own-metrics__condition-figure", "160/400"
      assert_select ".own-metrics__status", "Encore 240 sets"
    end
    assert_select ".own-metrics__condition:nth-child(2) .own-metrics__status", "Encore 89 jours"
    assert_select ".own-metrics [style]", false
  end

  test "the removed parts are gone: the career sentences, the mutation, the race rows and the evolution" do
    measure
    rival(:moderator, "Bo", sets: 5)
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__card, .own-metrics__race, .own-metrics__racer, .own-metrics__chart, .own-metrics__legend, .own-metrics__career, .own-metrics__progress", false
    assert_select ".own-metrics .org-place__value", text: /%/, count: 0
    assert_no_match(/Mutation possible|Évolution|Course au Comité/, panel.to_s)
  end

  test "the panel carries no database id and no token of another member" do
    measure
    other = rival(:moderator, "Bo", sets: 5)
    sign_in(@owner)

    get me_path(locale: :en)

    html = panel.to_s
    assert_no_match(/#{@owner.id}\b|#{other.id}\b|#{other.token}/, html.gsub(/\d{1,3}(,\d{3})+/, ""))
    assert_select ".own-metrics__fresh", "Updated overnight"
    assert_select ".own-metrics .org-place__kicker", "My post"
  end

  test "a member outside the race reads an em dash for the rank" do
    measure
    rival(:moderator, "Bo", sets: 5)
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_equal [ "0", "—" ], css_select(".own-metrics .org-place__value").map { it.text.strip }
  end

  test "an owner with no standing reads one line saying they are not measured" do
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics .empty-state__line", 1
    assert_select ".own-metrics .empty-state__line", /Pas encore mesuré/
    assert_select ".own-metrics__condition, .own-metrics__track, .org-place", false
  end

  test "at grade 5 there are no conditions" do
    measure(grade: 5, figure: 900)
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__next", false
    assert_select ".own-metrics__condition", false
    assert_select ".own-metrics__step--current .visually-hidden", "Grade 5, grade actuel"
  end

  test "the grade 5 conditions include the service's top feat, met or not" do
    measure(grade: 4, service: "exploration", figure: 700)
    record_achievement!(@owner, "prospecting_targets_exceeded", at: Time.utc(2026, 11, 3, 8))
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__condition", 3
    assert_select ".own-metrics__condition--met .own-metrics__condition-name", "Objectifs de prospection dépassés"
    assert_select ".own-metrics__condition--met .own-metrics__status", "Remplie"
    assert_select ".own-metrics__condition--met svg[role=meter][aria-valuenow='1'][aria-valuemax='1']"
    assert_select ".own-metrics__count", "2 / 3"
  end

  test "an unearned top feat reads as not earned yet" do
    measure(grade: 4, service: "exploration", figure: 700)
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__condition", 3
    assert_select ".own-metrics__condition--met", 1
    assert_select ".own-metrics__condition .own-metrics__status", "Pas encore obtenu"
    assert_select ".own-metrics__count", "1 / 3"
  end

  test "a member whose post is suspended reads it under the track" do
    measure
    date_claims!(@owner, 40.days.ago.utc.to_date)
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__note", /Votre poste est actuellement suspendu pour inactivité/
  end

  test "an active member has no suspension line" do
    measure
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__note", false
  end

  test "the focus stays the stored worn service for a member who chose no title" do
    measure(service: "archives", grade: 3)
    change_standing!(@owner, "bourse", percentile: 95)
    choose_title_display!(@owner, "none")
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".org-place__service", /Service des Archives · grade 3 sur 5/
  end

  test "the owner's own public page shows the own panel and no public one" do
    measure
    sign_in(@owner)

    get brother_path(locale: :fr, token: @owner.token)

    assert_select ".own-metrics", 1
    assert_select ".own-metrics .own-metrics__kicker", "Mes indicateurs"
    assert_select ".own-metrics__condition", 2
  end

  test "another member's public page shows the public panel: the post tile and the track, with no condition rows" do
    measure
    rival(:moderator, "Bo", sets: 5)
    complete_sets(@owner, 3, reached_at: 1.hour.ago)
    sign_in(@other)

    get brother_path(locale: :fr, token: @owner.token)

    assert_response :success
    assert_select ".own-metrics", 1
    assert_select ".own-metrics .own-metrics__kicker", "Indicateurs"
    assert_select ".own-metrics__fresh", "Mis à jour cette nuit"
    assert_select ".own-metrics a.org-place[href=?]", chart_path do
      assert_select ".org-place__kicker", "Son poste"
      assert_select ".org-place__title", "Archiviste"
      assert_select ".org-place__service", "Service des Archives · grade 3 sur 5"
      assert_equal [ "3", "2e" ], css_select(".org-place__value").map { it.text.strip }
    end
    assert_select ".own-metrics__track > li", 6
    assert_select ".own-metrics__step--current .visually-hidden", "Grade 3, grade actuel"
    assert_select ".own-metrics__next, .own-metrics__condition, .own-metrics svg[role=meter]", false
    assert_select ".own-metrics [style]", false
  end

  test "a signed-out visitor reads the public panel of a public profile" do
    measure

    get brother_path(locale: :fr, token: @owner.token)

    assert_response :success
    assert_select ".own-metrics .own-metrics__kicker", "Indicateurs"
    assert_select ".own-metrics .org-place__title", "Archiviste"
  end

  test "the public panel sits between the showcase and the profile's other blocks" do
    measure
    sign_in(@other)

    get brother_path(locale: :fr, token: @owner.token)

    html = response.body
    assert_operator html.index("own-metrics__head"), :>, html.index("profile__stage") || 0
    assert_operator html.index("own-metrics__head"), :<, html.index("profile-fortune") || html.length
  end

  test "a friend sees the public panel of a friends-only profile" do
    measure
    @owner.update!(visibility: "friends_only")
    make_friends(@owner, @other)
    sign_in(@other)

    get brother_path(locale: :fr, token: @owner.token)

    assert_response :success
    assert_select ".own-metrics .org-place__title", "Archiviste"
  end

  test "a player with no post shows the tile as no post, figures at zero and an empty track" do
    sign_in(@other)

    get brother_path(locale: :fr, token: @owner.token)

    assert_response :success
    assert_select ".own-metrics .org-place__kicker", "Son poste"
    assert_select ".own-metrics .org-place__title", "Sans poste"
    assert_select ".own-metrics .org-place__service", false
    assert_equal [ "0", "—" ], css_select(".own-metrics .org-place__value").map { it.text.strip }
    assert_select ".own-metrics a.org-place[href=?]", grand_inventory_path(locale: :fr, tab: "chart")
    assert_select ".own-metrics__track > li", 6
    assert_select ".own-metrics__step--reached, .own-metrics__step--current", false
  end

  test "a private profile shows no panel to a stranger" do
    measure
    @owner.update!(visibility: "private")
    sign_in(@other.tap { it.update_columns(role: "player") })

    get brother_path(locale: :fr, token: @owner.token)

    assert_response :not_found
    assert_select ".own-metrics", false
  end

  test "a friends-only profile shows no panel to a stranger or a visitor" do
    measure
    @owner.update!(visibility: "friends_only")
    get brother_path(locale: :fr, token: @owner.token)
    assert_select ".own-metrics", false

    sign_in(@other.tap { it.update_columns(role: "player") })
    get brother_path(locale: :fr, token: @owner.token)
    assert_select ".own-metrics", false
  end

  test "the public summary and collection pages load no metrics" do
    measure
    sign_in(@other)
    calls = []

    stub_singleton(Game::OwnMetrics, :for, ->(*args, **) { calls << args }) do
      stub_singleton(Game::PublicMetrics, :for, ->(*args, **) { calls << args }) do
        get brother_summary_path(locale: :fr, token: @owner.token)
        get brother_collection_path(locale: :fr, token: @owner.token)
      end
    end

    assert_empty calls
  end

  test "another member's page never loads the owner's own metrics" do
    measure
    sign_in(@other)
    calls = []

    stub_singleton(Game::OwnMetrics, :for, ->(*args, **) { calls << args }) do
      get brother_path(locale: :fr, token: @owner.token)
    end

    assert_empty calls
  end

  test "a GET of Moi and of both public pages writes nothing" do
    measure
    sign_in(@owner)

    assert_empty written_statements { get me_path(locale: :fr) }
    assert_empty written_statements { get brother_path(locale: :fr, token: @owner.token) }

    sign_in(@other)
    assert_empty written_statements { get brother_path(locale: :fr, token: @owner.token) }
  end
end
