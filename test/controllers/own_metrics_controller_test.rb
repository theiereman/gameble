require "test_helper"
require_relative "../support/active_titles"
require_relative "../support/singleton_stub"
require_relative "../support/steam_sign_in"

# The owner's own-metrics panel on their own page and on their own public page, never
# on anyone else's view of them.
class OwnMetricsControllerTest < ActionDispatch::IntegrationTest
  include ActiveTitles
  include SingletonStub
  include SteamSignIn

  setup do
    @owner = accounts_players(:player)
    @owner.update_columns(persona_name: "Lea")
    @other = accounts_players(:administrator)
    @week = Game::WeeklyGoal.week_start(Time.current)
  end

  def measure(grade: 3, service: "archives", figure: 160)
    wear_post(@owner, service:, grade:)
    Game::Services::KEYS.each do |key|
      Game::Services::GRADES.each { |step| Game::ServiceThreshold.create!(service: key, grade: step.grade, value: 100 * step.grade, computed_on: Date.current) }
      Game::ServiceStanding.create!(player_id: @owner.id, service: key, figure: key == service ? figure : 30, percentile: key == service ? 80 : 40)
    end
  end

  def snapshot_weeks(count)
    count.times do |back|
      Game::Services::KEYS.each { |key| Game::ServiceSnapshot.create!(player_id: @owner.id, week_start: @week - 7 * back, service: key, figure: 1, percentile: key == "archives" ? 80 - back : 40) }
    end
  end

  def written_statements(&request)
    statements = []
    record = ->(*, payload) { statements << payload[:sql] if payload[:sql].match?(/\A\s*(INSERT|UPDATE|DELETE)\b/i) }
    ActiveSupport::Notifications.subscribed(record, "sql.active_record", &request)
    statements
  end

  def count_sets(player, count)
    first = Game::SetTier.count + 900_000
    Game::SetTier.insert_all!(Array.new(count) { { player_id: player.id, set_id: first + it, tier: "complete", reached_by: "trade", reached_at: 1.hour.ago } })
  end

  def rival(name, persona, sets:)
    player = accounts_players(name)
    player.update_columns(persona_name: persona)
    claim_days(player, 1)
    Game::ServiceGrade.create!(player_id: player.id, service: "archives", grade: 3)
    count_sets(player, sets)
    player
  end

  def panel = css_select(".own-metrics").first

  test "the owner's Moi shows the career, the next grade's two gauges, the mutation and the evolution" do
    measure
    snapshot_weeks(3)
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_response :success
    assert_select ".own-metrics .own-metrics__kicker", text: "Mes indicateurs"
    assert_select ".own-metrics__fresh", "Mis à jour cette nuit"
    assert_select ".own-metrics__track > li", 6
    assert_select ".own-metrics__step--current .visually-hidden", "Grade 3, grade actuel"
    assert_select ".own-metrics__post", "Archiviste"
    assert_select ".own-metrics__grade", "Service des Archives, grade 3 sur 5"
    assert_select ".own-metrics__progress", /Aucune condition sur 2 remplie pour devenir Archiviste senior/
    assert_select ".own-metrics__card", 3
    assert_select "svg.own-metrics__gauge[role=meter][aria-valuemin='0'][aria-valuemax='400'][aria-valuenow='160'][aria-valuetext='160 sur 400 requis']"
    assert_select ".own-metrics__status", /En cours, il en manque 240/
    assert_select ".own-metrics__status", /En cours, il en manque 89/
    assert_select ".own-metrics__big--text", "Bourse"
    assert_select "svg.own-metrics__chart[role=img][aria-label^='Évolution de votre position par service']"
    assert_select "svg.own-metrics__chart polyline.own-metrics__line--focus", 1
    assert_select ".own-metrics [style]", false
  end

  test "the panel carries no database id" do
    measure
    snapshot_weeks(2)
    sign_in(@owner)

    get me_path(locale: :en)

    html = panel.to_s
    assert_no_match(/#{@owner.id}\b/, html.gsub(/\d{1,3}(,\d{3})+/, ""))
    assert_select ".own-metrics__fresh", "Updated overnight"
  end

  test "the owner's own public page shows the panel; a stranger, a signed-out visitor and a friend do not" do
    measure
    sign_in(@owner)
    get brother_path(locale: :fr, token: @owner.token)
    assert_select ".own-metrics", 1

    delete session_path(locale: :fr)
    get brother_path(locale: :fr, token: @owner.token)
    assert_response :success
    assert_select ".own-metrics", false

    sign_in(@other)
    get brother_path(locale: :fr, token: @owner.token)
    assert_response :success
    assert_select ".own-metrics", false
  end

  test "another member's public page and a friend's profile never load the metrics" do
    measure
    low, high = [ @owner.id, @other.id ].minmax
    Game::Friendship.create!(low_player_id: low, high_player_id: high)
    sign_in(@other)
    calls = []

    stub_singleton(Game::OwnMetrics, :for, ->(*args, **) { calls << args }) do
      get brother_path(locale: :fr, token: @owner.token)
      get brother_summary_path(locale: :fr, token: @owner.token)
      get brother_collection_path(locale: :fr, token: @owner.token)
      get friend_profile_path(locale: :fr, token: @owner.token)
      assert_response :success
      assert_select ".own-metrics", false
    end

    assert_empty calls
  end

  test "a signed-in owner's public summary does not load the metrics either" do
    measure
    sign_in(@owner)
    calls = []

    stub_singleton(Game::OwnMetrics, :for, ->(*args, **) { calls << args }) do
      get brother_summary_path(locale: :fr, token: @owner.token)
    end

    assert_empty calls
  end

  test "an owner with no standing reads one line saying they are not measured" do
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics .empty-state__line", 1
    assert_select ".own-metrics .empty-state__line", /Pas encore mesuré/
    assert_select ".own-metrics__card", false
    assert_select ".own-metrics__track", false
  end

  test "at grade 5 there are no conditions and no mutation, only the highest grade line" do
    measure(grade: 5, figure: 900)
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__progress", /plus haut grade/
    assert_select ".own-metrics__card", false
  end

  test "the grade 5 conditions include the service's top feat" do
    measure(grade: 4, service: "exploration", figure: 700)
    Game::AchievementUnlock.record(@owner.id, "prospecting_targets_exceeded", Time.utc(2026, 11, 3, 8))
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__card", 4
    assert_select ".own-metrics__card--met .own-metrics__card-title", "Objectifs de prospection dépassés"
    assert_select ".own-metrics__card--met .own-metrics__note", "Obtenu le 3 novembre 2026."
    assert_select ".own-metrics__progress", /2 conditions sur 3 remplies pour devenir Responsable de l'Exploration/
  end

  test "an unearned top feat reads as pending with one condition missing" do
    measure(grade: 4, service: "exploration", figure: 700)
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__card", 4
    assert_select ".own-metrics__card--met", 1
    assert_select ".own-metrics__card .own-metrics__note", "Pas encore obtenu."
    assert_select ".own-metrics__status", "En cours, il en manque 1"
    assert_select ".own-metrics__progress", /1 condition sur 3 remplie pour devenir Responsable de l'Exploration/
  end

  test "a threshold that rose over four weeks shows its rise on the card and its zone on the gauge" do
    measure
    Game::ServiceThresholdSnapshot.create!(week_start: @week - 28, service: "archives", grade: 4, value: 360)
    Game::ServiceThresholdSnapshot.create!(week_start: @week, service: "archives", grade: 4, value: 400)
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__rise", "▲ 40 en 4 semaines"
    assert_select "rect.own-metrics__gauge-rise", 1
  end

  test "without a rise there is neither text nor zone" do
    measure
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__rise", false
    assert_select "rect.own-metrics__gauge-rise", false
  end

  test "the evolution plots the latest twelve weeks and lists its marks" do
    measure
    snapshot_weeks(14)
    Game::PromotionNotice.create!(player_id: @owner.id, service: "archives", grade: 3, created_at: Time.current)
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select "polyline.own-metrics__line--focus" do |lines|
      assert_equal 12, lines.first["points"].split.size
    end
    assert_select "svg.own-metrics__chart polygon.own-metrics__mark--promotion", 1
    assert_select ".own-metrics__marks li", /promotion, Archiviste/
    assert_select ".own-metrics__legend li", 7
  end

  test "before the first snapshot the evolution says it is coming" do
    measure
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__evolution .empty-state__line", /première mise à jour/
    assert_select ".own-metrics__chart", false
  end

  test "a GET of Moi and of the own public page writes nothing" do
    measure
    snapshot_weeks(2)
    sign_in(@owner)

    assert_empty written_statements { get me_path(locale: :fr) }
    assert_empty written_statements { get brother_path(locale: :fr, token: @owner.token) }
  end

  test "the owner reads the race for the seat: the number one, themselves and the member behind, with the gaps" do
    measure
    rival(:moderator, "Bo", sets: 5)
    rival(:administrator, "Cy", sets: 2)
    count_sets(@owner, 3)
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_response :success
    assert_select ".own-metrics__race .own-metrics__kicker", "Course au Comité, Archives"
    assert_select ".own-metrics__race .own-metrics__note", text: /Clôture à la publication de la saison 2\./
    assert_select ".own-metrics__racer", 3
    assert_select ".own-metrics__racer:nth-child(1) .own-metrics__racer-name", "Bo"
    assert_select ".own-metrics__racer:nth-child(1) .visually-hidden", "Rang 1"
    assert_select ".own-metrics__racer:nth-child(1) .own-metrics__racer-figure", "5 sets complétés"
    assert_select ".own-metrics__racer--me .own-metrics__racer-name", "Vous"
    assert_select ".own-metrics__racer--me .own-metrics__bar-fill[width='60.0']"
    assert_select ".own-metrics__racer .own-metrics__bar[aria-hidden=true]", 3
    assert_select ".own-metrics__race .own-metrics__status", "Bo a 2 sets complétés d'avance sur vous."
    assert_select ".own-metrics__race .own-metrics__status", "Cy est à 1 set complété derrière vous."
    assert_select ".own-metrics__race [style]", false
    assert_select ".own-metrics__race a", false
    assert_select ".own-metrics__card", 3
  end

  test "the race carries no database id and no token of another member" do
    measure
    other = rival(:moderator, "Bo", sets: 5)
    count_sets(@owner, 3)
    sign_in(@owner)

    get me_path(locale: :en)

    html = css_select(".own-metrics__race").to_s
    assert_no_match(/#{@owner.id}\b|#{other.id}\b|#{other.token}/, html)
    assert_select ".own-metrics__race .own-metrics__kicker", "Race for the Executive Committee, Archives"
  end

  test "below grade 3 the race says the seat is contested from grade 3 and lists nobody" do
    measure(grade: 2)
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__race .own-metrics__note", "Le siège de ce service se dispute à partir du grade 3."
    assert_select ".own-metrics__racer", false
  end

  test "with nobody in the race the seat is up for grabs" do
    measure
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__race .own-metrics__note", "Personne n'est encore en course\u202f: le siège est à prendre."
    assert_select ".own-metrics__racer", false
  end

  test "a member with nothing counted sees the number one and that they are not in the race" do
    measure
    rival(:moderator, "Bo", sets: 5)
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__racer", 1
    assert_select ".own-metrics__race .own-metrics__note", /Vous n'êtes pas encore en course/
    assert_select ".own-metrics__race .own-metrics__status", false
  end

  test "a member level with the number one reads who wins the tie instead of a gap" do
    measure
    rival(:moderator, "Bo", sets: 3)
    count_sets(@owner, 3)
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__race .own-metrics__status", "À égalité avec Bo, qui passe devant au plus ancien dernier relevé."
  end

  test "a member level with the member behind reads that they win the tie" do
    measure
    count_sets(@owner, 3)
    rival(:moderator, "Bo", sets: 3)
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__race .own-metrics__status", "À égalité avec Bo, mais vous passez devant au plus ancien dernier relevé."
  end

  test "a racer whose profile the owner cannot see is nameless, with the figure and the gap still shown" do
    measure
    other = rival(:moderator, "Bo", sets: 5)
    other.update!(visibility: "private")
    count_sets(@owner, 3)
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__racer:nth-child(1) .own-metrics__racer-name", "Joueur sans nom"
    assert_select ".own-metrics__racer:nth-child(1) .own-metrics__racer-figure", "5 sets complétés"
    assert_select ".own-metrics__race .own-metrics__status", "Joueur sans nom a 2 sets complétés d'avance sur vous."
    assert_no_match(/Bo\b/, css_select(".own-metrics__race").to_s)
  end

  def lapse_bonus
    Game::DailyBonusClaim.where(player_id: @owner.id).update_all(day: 40.days.ago.utc.to_date)
  end

  test "a member whose post is suspended reads it in the career area and that the race is out of reach for that reason" do
    measure
    rival(:moderator, "Bo", sets: 5)
    count_sets(@owner, 4)
    lapse_bonus
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__career .own-metrics__note", /Votre poste est actuellement suspendu pour inactivité/
    assert_select ".own-metrics__race .own-metrics__note", /Votre poste est suspendu pour inactivité/
    assert_select ".own-metrics__race .own-metrics__note", text: /Vous n'êtes pas encore en course/, count: 0
    assert_select ".own-metrics__racer", 1
  end

  test "an active member's career area carries no suspension line" do
    measure
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__career .own-metrics__note", false
  end

  test "the focus stays the stored worn service for a member who chose no title" do
    measure(service: "archives", grade: 3)
    Game::ServiceStanding.where(player_id: @owner.id, service: "bourse").update_all(percentile: 95)
    Game::PlayerState.where(player_id: @owner.id).update_all(title_display: "none")
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__grade", /Service des Archives, grade 3 sur 5/
  end

  test "at grade 5 the race still shows, without next conditions" do
    measure(grade: 5, figure: 900)
    count_sets(@owner, 2)
    sign_in(@owner)

    get me_path(locale: :fr)

    assert_select ".own-metrics__next", false
    assert_select ".own-metrics__race .own-metrics__racer--me", 1
    assert_select ".own-metrics__race .own-metrics__status", "Aucun autre membre n'est en course."
  end

  test "the race shows on the owner's own public page and never to others" do
    measure
    count_sets(@owner, 3)
    sign_in(@owner)
    get brother_path(locale: :fr, token: @owner.token)
    assert_select ".own-metrics__race", 1

    sign_in(@other)
    get brother_path(locale: :fr, token: @owner.token)
    assert_select ".own-metrics__race", false
  end

  test "a GET of Moi with a race in progress writes nothing" do
    measure
    rival(:moderator, "Bo", sets: 5)
    count_sets(@owner, 3)
    sign_in(@owner)

    assert_empty written_statements { get me_path(locale: :fr) }
  end
end
