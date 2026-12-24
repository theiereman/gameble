require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/catalog/test/support/catalog_sets"
require_relative "../../app/domains/game/test/support/set_tiers"

class OwnProfileSheetsControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include CatalogSets
  include SetTiers

  APP = "Gameble Android; Hotwire Native Android; Turbo Native Android; bridge-components: [sign-in share haptics]".freeze

  setup { sign_in(accounts_players(:player)) }

  test "each profile sheet is served on its own, its title over its choices, without the screen's chrome" do
    { title: "me-title-sheet", avatar: "me-avatar-sheet", back: "me-back-sheet", theme: "me-theme-sheet" }.each do |sheet, id|
      get me_sheet_path(sheet, locale: :en), headers: { "User-Agent" => APP }

      assert_response :ok
      assert_select "body.sheet-body section##{id}.sheet-page h1.modal__title"
      assert_select "dialog:not(#confirm-dialog):not(#card-window-dialog)", 0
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
    patch personalization_title_path(locale: :en), params: { title: "none" }, headers: { "User-Agent" => APP }

    assert_response :redirect
    assert_equal "/refresh_historical_location", URI(response.location).path
  end

  test "in a browser a title chosen leads back to the profile" do
    patch personalization_title_path(locale: :en), params: { title: "none" }

    assert_redirected_to me_path(locale: :en)
  end
end
