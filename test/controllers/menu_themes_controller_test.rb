require "test_helper"
require_relative "../support/game_packs"
require_relative "../support/game_sets"
require_relative "../support/steam_sign_in"

class MenuThemesControllerTest < ActionDispatch::IntegrationTest
  include GamePacks
  include GameSets
  include SteamSignIn

  APP = "Gameble Android; Hotwire Native Android; Turbo Native Android; bridge-components: [sign-in share haptics]".freeze

  setup do
    @player = accounts_players(:player)
    @rpg_set = complete("rpg")
  end

  def complete(key, player: @player)
    set_id = insert_set([], { complete: 5 }, key:)
    Game::SetTier.create!(player_id: player.id, set_id:, tier: "complete", reached_by: "trade", reached_at: Time.current)
    set_id
  end

  def choose(theme, locale: :en) = patch(personalization_theme_path(locale:), params: { theme: }, as: :json)

  def stored = Game::PlayerState.where(player_id: @player.id).pick(:active_menu_theme)

  def chosen = game_events(@player, Game::MenuThemeChosen).map(&:data)

  def written_statements(&request)
    statements = []
    record = ->(*, payload) { statements << payload[:sql] if payload[:sql].match?(/\A\s*(INSERT|UPDATE|DELETE)\b/i) }
    ActiveSupport::Notifications.subscribed(record, "sql.active_record", &request)
    statements
  end

  def assert_page_wears(theme)
    assert_response :success
    assert_select "html[data-menu-theme=?]", theme
    assert_select "meta[name='menu-theme'][content=?]", theme
  end

  def assert_page_wears_no_theme
    assert_response :success
    assert_select "html[data-menu-theme]", 0
    assert_select "meta[name='menu-theme'][content='']", 1
  end

  test "a visitor is sent to sign in" do
    patch personalization_theme_path(locale: :en), params: { theme: "rpg" }

    assert_response :redirect
    assert_nil stored
  end

  test "choosing a held theme in JSON answers with the theme and its announcement, and a page of each layout then names it on its root" do
    sign_in(@player)

    choose("rpg", locale: :fr)

    assert_response :success
    assert_equal({ "theme" => "rpg", "announcement" => "Thème de menu appliqué. Vos menus prennent les couleurs de « RPG »." }, response.parsed_body)
    assert_equal "rpg", stored
    assert_equal [ { player_id: @player.id, theme: "rpg" } ], chosen

    get me_path(locale: :en)
    assert_page_wears "rpg"
    assert_select "header.top-bar"

    get me_sheet_path(:back, locale: :en), headers: { "User-Agent" => APP }
    assert_page_wears "rpg"
    assert_select "body.sheet-body"
  end

  test "a frame answer names the theme in its head, for the page that takes it in" do
    sign_in(@player)
    choose("rpg")

    get me_path(locale: :en), headers: { "Turbo-Frame" => "collection-results" }

    assert_response :success
    assert_select "meta[name='menu-theme'][content=rpg]", 1
  end

  test "choosing without script stores the theme and leads back to Me, which wears it" do
    sign_in(@player)

    patch personalization_theme_path(locale: :en), params: { theme: "rpg" }

    assert_redirected_to me_path(locale: :en)
    assert_equal "rpg", stored
    follow_redirect!
    assert_page_wears "rpg"
  end

  test "a theme the player does not hold is refused, even forged, and nothing is written" do
    complete("horror", player: accounts_players(:moderator))
    sign_in(@player)

    assert_no_difference -> { Rails.configuration.event_store.read.count } do
      choose("horror")
      assert_response :unprocessable_content
      assert_equal({ "code" => "theme_locked", "message" => "This menu theme is still locked." }, response.parsed_body["error"])

      choose("not-a-theme")
      assert_response :unprocessable_content
      assert_equal({ "code" => "unknown_theme", "message" => "That menu theme does not exist." }, response.parsed_body["error"])
    end

    assert_nil stored
    get me_path(locale: :en)
    assert_page_wears_no_theme
  end

  test "the empty choice returns to the default theme and takes the theme off the root" do
    sign_in(@player)
    choose("rpg")

    choose("")

    assert_response :success
    assert_equal({ "theme" => nil, "announcement" => "Menu theme removed. Your menus are back to their original colours." }, response.parsed_body)
    assert_nil stored
    assert_equal [ "rpg", nil ], chosen.map { it[:theme] }
    get me_path(locale: :en)
    assert_page_wears_no_theme
  end

  test "a theme whose set is no longer complete leaves the root, the choice kept" do
    sign_in(@player)
    choose("rpg")
    Game::SetTier.where(set_id: @rpg_set).delete_all

    get me_path(locale: :en)

    assert_page_wears_no_theme
    assert_equal "rpg", stored
  end

  test "a back-office page keeps the original colours, the theme staying on the staff member's own pages" do
    staff = accounts_players(:administrator)
    complete("horror", player: staff)
    sign_in(staff)
    choose("horror")

    get back_office_path(locale: :en)
    assert_page_wears_no_theme
    assert_select "body.is-back-office"

    get me_path(locale: :en)
    assert_page_wears "horror"
  end

  test "nobody else sees the theme: another player's pages and the signed-out pages carry none" do
    sign_in(@player)
    choose("rpg")

    sign_in(accounts_players(:moderator))
    [ me_path(locale: :en), brother_path(locale: :en, token: @player.token) ].each do |page|
      get page
      assert_page_wears_no_theme
    end

    delete session_path(locale: :en)
    get home_path(locale: :en)
    assert_page_wears_no_theme
  end

  test "a GET writes nothing, with a theme on the root or without" do
    sign_in(@player)
    choose("rpg")

    assert_empty written_statements { get me_path(locale: :en) }
    assert_page_wears "rpg"

    assert_empty written_statements { get me_sheet_path(:back, locale: :en), headers: { "User-Agent" => APP } }
    assert_page_wears "rpg"

    choose("")
    assert_empty written_statements { get me_path(locale: :en) }
    assert_page_wears_no_theme
  end
end
