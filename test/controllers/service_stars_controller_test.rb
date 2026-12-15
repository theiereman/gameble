require "test_helper"
require_relative "../support/active_titles"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/friendships"

class ServiceStarsControllerTest < ActionDispatch::IntegrationTest
  include ActiveTitles
  include SteamSignIn
  include Friendships

  setup do
    @owner = accounts_players(:player)
    @owner.update!(persona_name: "Lea")
    @other = accounts_players(:administrator)
  end

  def star_path(locale: :fr, token: @owner.token) = brother_services_path(locale:, token:)

  def rows = css_select(".service-star__row").map { |row| row.css("th, td").map { it.text.squish } }

  def graded_by_the_job
    claim_bonus_days(@owner, 14)
    complete_sets(@owner, 2)
    claim_bonus_days(@other, 1)
    grade_members
  end

  test "a public member's star reads their post, its service, a radar and a row per service, for a signed-out visitor" do
    graded_by_the_job

    get star_path

    assert_response :success
    assert_select ".service-star__heading", "Archiviste junior"
    assert_select ".service-star__service", "Service des Archives"
    assert_select "svg.service-star__radar[role=img][aria-label^='Archives : top 50 %, Bourse : top 100 %']"
    assert_select ".service-star__label--worn", "Archives"
    assert_select ".service-star__row--worn .service-star__name", "Archives"
    assert_equal [ "Archives", "Archiviste junior", "top 50 %" ], rows.first
    assert_equal [ "Stratégie", "Aucun poste", "top 100 %" ], rows.last
    assert_select "[style]", false
  end

  test "the shares shown are the star's percentiles turned into a top share" do
    graded_by_the_job

    get star_path(locale: :en)

    star = Game::ServiceStar.for(@owner, nil)
    assert_equal star.rows.map { "top #{100 - it.percentile}%" }, rows.map(&:last)
    assert_equal [ "Archives", "Exchange", "Trades", "Exploration", "Strategy" ], rows.map(&:first)
  end

  test "a seat shows in place of the post on its service's row, with its season, in both languages" do
    graded_by_the_job
    seat!("archives", 1, @owner)

    get star_path(locale: :en)

    assert_select ".service-star__heading", "Director of the Archives"
    assert_select ".service-star__row--worn .service-star__post .profile-title--seat", "Director of the Archives"
    assert_select ".service-star__seat", false
    assert_select ".service-star__row--worn .service-star__post", text: "Director of the Archives"
    assert_select ".service-star__post .profile-title--link", 0
    assert_select ".service-star__post svg", 0

    get star_path(locale: :fr)

    assert_select ".service-star__row--worn .service-star__post", text: "Direction des Archives"
    assert_no_match(/Comité de direction, saison/, response.body)
  end

  test "no row carries the raw figure and the table has three columns" do
    graded_by_the_job

    get star_path(locale: :en)

    assert_select ".service-star__figure", false
    assert_select ".service-star__table thead th", 3
    assert_equal [ 3 ] * 5, css_select(".service-star__row").map { it.element_children.size }
    assert_no_match(/sets completed|PiCoins of turnover/, response.body)
  end

  test "a member never measured shows the heading and one line instead of the radar" do
    get star_path(locale: :en)

    assert_response :success
    assert_select ".service-star__heading", "No post"
    assert_select ".service-star__unmeasured", "Not measured yet."
    assert_select ".service-star svg", false
    assert_select ".service-star table", false
  end

  test "a moderator's staff title heads their star with no service line" do
    moderator = accounts_players(:moderator)
    Game::ChooseTitleDisplay.new.call(player: moderator, display: "staff").value!

    get star_path(token: moderator.token)

    assert_select ".service-star__heading", "Officier"
    assert_select ".service-star__service", false
  end

  test "a private member's star is unavailable to another player, open to staff and to themselves" do
    @owner.update!(visibility: "private")
    viewer = accounts_players(:moderator)
    viewer.update!(role: "player")

    sign_in(viewer)
    get star_path
    assert_response :not_found
    assert_select ".profile-unavailable"

    viewer.update!(role: "moderator")
    get star_path
    assert_response :success

    sign_in(@owner)
    get star_path
    assert_response :success
  end

  test "a friends-only member's star is open to a friend and not to a stranger or a visitor" do
    @owner.update!(visibility: "friends_only")
    get star_path
    assert_response :not_found

    friend = accounts_players(:moderator)
    friend.update!(role: "player")
    sign_in(friend)
    get star_path
    assert_response :not_found

    make_friends(@owner, friend)
    get star_path
    assert_response :success
  end

  test "a banned member and an unknown token answer the unavailable page" do
    get star_path(token: accounts_players(:banned).token)
    assert_response :not_found

    get star_path(token: "1" * 24)
    assert_response :not_found
  end

  test "a full visit shows the star as a sheet page, a frame request gets the frame alone" do
    get star_path

    assert_select "section.sheet-page turbo-frame#service-star .service-star"

    get star_path, headers: { "Turbo-Frame" => "service-star" }

    assert_select "turbo-frame#service-star .service-star"
    assert_select "section.sheet-page", 1
    assert_select "link[rel=stylesheet]", false
  end

  test "a frame request for an unavailable star answers its unavailable text inside the frame, with no layout" do
    @owner.update!(visibility: "private")

    get star_path(locale: :en), headers: { "Turbo-Frame" => "service-star" }

    assert_response :not_found
    assert_select "turbo-frame#service-star .service-star__heading", "Profile not available"
    assert_select "turbo-frame#service-star .service-star__unmeasured"
    assert_select "section.sheet-page", false
    assert_select "link[rel=stylesheet]", false
  end

  test "the page holds no database id" do
    graded_by_the_job

    get star_path

    assert_no_match(/\b#{@owner.id}\b/, response.body)
    assert_select "[data-id], [id*='#{@owner.id}']", false
  end
end
