require "test_helper"
require_relative "../support/game_sets"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/catalog/test/support/catalog_sets"
require_relative "../../app/domains/game/test/support/progress_rows"

class OwnProfileSheetsControllerTest < ActionDispatch::IntegrationTest
  include GameSets
  include SteamSignIn
  include CatalogSets
  include ProgressRows

  STREAM = { "Accept" => "text/vnd.turbo-stream.html" }.freeze
  APP = "Gameble Android; Hotwire Native Android; Turbo Native Android; bridge-components: [sign-in share haptics]".freeze

  setup { sign_in(accounts_players(:player)) }

  test "each profile sheet is served on its own, its title over its choices, without the screen's chrome" do
    { title: "me-title-sheet", avatar: "me-avatar-sheet", back: "me-back-sheet", theme: "me-theme-sheet" }.each do |sheet, id|
      get me_sheet_path(sheet, locale: :en), headers: { "User-Agent" => APP }

      assert_response :ok
      assert_select "body.sheet-body section##{id}.sheet-page h1.modal__title"
      assert_select "dialog:not(#confirm-dialog)", 0
      assert_select "header.top-bar", 0
    end
  end

  test "a sheet that is not the profile's is not found" do
    assert_raises(ActionController::RoutingError) { Rails.application.routes.recognize_path("/en/me/sheets/settings") }
  end

  test "a visitor is led to sign in instead of a sheet" do
    delete session_path

    get me_sheet_path(:title, locale: :en), headers: { "User-Agent" => APP }

    assert_response :see_other
  end

  test "in the app the profile's openers lead to the sheets' pages; in a browser they raise the sheets in place" do
    get me_path(locale: :en), headers: { "User-Agent" => APP }
    assert_select "a[href='#{me_sheet_path(:title, locale: :en)}']"
    assert_select "a[href='#{me_sheet_path(:avatar, locale: :en)}']"
    assert_select "a[href='#{me_sheet_path(:back, locale: :en)}']"
    assert_select "a[href='#{me_sheet_path(:theme, locale: :en)}']"

    get me_path(locale: :en)
    assert_select "a[href='#me-title-sheet'][data-bottom-sheet-opens=me-title-sheet]"
  end

  test "the menu theme sheet on its own is a radio group named by its heading, whose forms submit by themselves and whose keys still move the focus" do
    get me_sheet_path(:theme, locale: :en), headers: { "User-Agent" => APP }

    assert_select "title", /\AMenu theme/
    assert_select "section#me-theme-sheet h1#me-theme-sheet-title", "Menu theme"
    assert_select "[data-controller=menu-theme-picker][data-action='keydown->menu-theme-picker#move'] [role=radiogroup][aria-labelledby=me-theme-sheet-title] [role=radio]", 44
    assert_select "[data-key=default] form[action='/en/personalization/theme'] button[role=radio][aria-checked=true]", 1
    assert_select "[data-key=rpg] button[aria-disabled=true][data-action='menu-theme-picker#explain']", 1
  end

  test "in the app a theme chosen in its sheet closes the sheet and refreshes the profile under it" do
    patch personalization_theme_path(locale: :en), params: { theme: "" }, headers: { "User-Agent" => APP }

    assert_response :redirect
    assert_equal "/refresh_historical_location", URI(response.location).path
  end

  test "in the app a title chosen in its sheet closes the sheet and refreshes the profile under it" do
    patch personalization_title_path(locale: :en), params: { title: "" }, headers: { "User-Agent" => APP }

    assert_response :redirect
    assert_equal "/refresh_historical_location", URI(response.location).path
  end

  test "in a browser a title chosen leads back to the profile" do
    patch personalization_title_path(locale: :en), params: { title: "" }

    assert_redirected_to me_path(locale: :en)
  end

  # One title per rank given, on studios keyed studio-00 onwards, in that order.
  def earn_titles(ranks)
    season, cards = published_cards(1)
    player = accounts_players(:player)
    ranks.each_with_index do |tier, index|
      key = format("studio-%02d", index)
      set_id = insert_set([ cards.first ], {}, kind: "studio", key:, params: { "studio" => key }, season:)
      insert_reached_tiers!([ { player_id: player.id, set_id:, tier:, reached_by: "trade", reached_at: Time.current } ])
    end
  end

  def wear(key) = Game::ChooseProfileTitle.new.call(player: accounts_players(:player), rank: "novice", kind: "studio", key:).value!

  def chosen_values(selector = "") = css_select("#{selector} input[name=title]").map { it["value"] }

  def novices(range) = range.map { format("novice:studio:studio-%02d", it) }

  test "the titles sheet sends its first page, each rank headed once, and a link to the next; Me's sheet does too" do
    earn_titles([ "master", "master", *Array.new(33, "novice") ])

    get me_sheet_path(:title, locale: :en, page: "x")

    assert_equal %w[Master Novice], css_select(".me-sheet__heading").map(&:text)
    assert_equal [ "master:studio:studio-00", "master:studio:studio-01", *novices(2...30) ], chosen_values
    assert_select "#me-title-pages[data-next-page-target=pages] a[rel=next][data-turbo-stream][href=?]", me_sheet_path(:title, locale: :en, page: 2), "Load more"

    get me_path(locale: :en, page: 2)

    assert_equal 30, chosen_values("#me-title-sheet").size
    assert_select "#me-title-sheet [data-controller=next-page] #me-title-pages a[rel=next][href=?]", me_sheet_path(:title, locale: :en, page: 2)
  end

  test "the next titles page continues its rank without a new heading, then removes the link" do
    earn_titles([ "master", "master", *Array.new(33, "novice") ])

    get me_sheet_path(:title, locale: :en, page: 2), headers: STREAM

    assert_response :success
    assert_equal Mime[:turbo_stream], response.media_type
    assert_equal novices(30...35), chosen_values("turbo-stream[action=append][target=me-title-rank-novice] template")
    assert_select "turbo-stream[target=me-title-ranks]", false
    assert_select "turbo-stream template .me-sheet__heading", false
    assert_select "turbo-stream[action=replace][target=me-title-pages] template nav#me-title-pages[hidden]"
    assert_select "a[rel=next]", false
  end

  test "a titles page that starts a rank brings its heading; a page past the end answers the last one" do
    earn_titles([ *Array.new(30, "master"), *Array.new(5, "novice") ])

    get me_sheet_path(:title, locale: :en, page: 9), headers: STREAM

    assert_select "turbo-stream[target=me-title-rank-novice]", false
    assert_select "turbo-stream[action=append][target=me-title-ranks] template" do
      assert_select ".me-sheet__heading", "Novice"
      assert_select "ul#me-title-rank-novice input[name=title]", 5
    end
  end

  test "a worn title past the first page shows on its own after no title, kept and current, and no page repeats it" do
    earn_titles(Array.new(35, "novice"))
    wear("studio-34")

    get me_sheet_path(:title, locale: :en)

    assert_equal [ "No title", "Novice · studio-34" ], css_select(".me-sheet > ul.me-choices button.filter-chip").map { it.text.strip }
    assert_select "button[type=button][aria-current=true][data-action='bottom-sheet#close']", count: 1, text: "Novice · studio-34"
    assert_equal novices(0...30), chosen_values("#me-title-ranks")

    get me_sheet_path(:title, locale: :en, page: 2), headers: STREAM

    assert_equal novices(30...34), chosen_values("turbo-stream[target=me-title-rank-novice] template")
    assert_select "turbo-stream template [aria-current]", false
  end
end
