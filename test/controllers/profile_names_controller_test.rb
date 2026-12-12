require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/clerk_fake"

class ProfileNamesControllerTest < ActionDispatch::IntegrationTest
  include ClerkFake
  include SteamSignIn

  CLERK_USER = "user_discord".freeze

  def sign_in_through_clerk
    ClerkFake.install(users: {
      CLERK_USER => ClerkFake.api_user(CLERK_USER, accounts: [ { provider: "discord", uid: "discord-1", email: "mate@example.com" } ], email: "mate@example.com")
    })
    cookies["__session"] = ClerkFake.session_token(user_id: CLERK_USER)
    post clerk_session_path(locale: :en)
    assert session[:player_id]
  end

  test "a player without Steam changes their name from a sheet opened by the pencil beside it; the settings no longer hold it" do
    sign_in_through_clerk

    get me_path(locale: :fr)
    assert_select ".profile-band__name-row a.profile-band__name-edit[href='#me-name-sheet'][aria-label=?]", "Changer de pseudo"
    assert_select "#me-name-sheet .modal__title", "Pseudo"
    assert_select "#me-name-sheet form[action=?] input[name=name][maxlength='64'][aria-label=Pseudo]", "/fr/personalization/name"
    assert_select "#me-name-sheet label", false
    assert_select "#me-name-sheet .me-sheet__note", "64 caractères au plus."
    assert_select "[style]", false

    patch personalization_name_path(locale: :en), params: { name: "  Gabe the Brave " }

    assert_redirected_to me_path(locale: :en)
    assert_equal "Gabe the Brave", Accounts::PlayerById.call(session[:player_id]).persona_name
    follow_redirect!
    assert_select ".profile-band__name", /Gabe the Brave/

    get settings_path(locale: :en)
    assert_select "input[name=name]", false
  end

  test "an empty name is refused with a message" do
    sign_in_through_clerk

    patch personalization_name_path(locale: :en), params: { name: "  " }

    assert_redirected_to me_path(locale: :en)
    assert_equal I18n.t("errors.accounts.invalid_name", locale: :en), flash[:alert]
  end

  test "in the app the pencil leads to the name sheet's own page" do
    sign_in_through_clerk
    app = "Gameble Android; Hotwire Native Android; Turbo Native Android; bridge-components: [sign-in share haptics]"

    get me_path(locale: :en), headers: { "User-Agent" => app }
    assert_select "a.profile-band__name-edit[href=?]", me_sheet_path(:name, locale: :en)

    get me_sheet_path(:name, locale: :en), headers: { "User-Agent" => app }
    assert_select "section#me-name-sheet.sheet-page form input[name=name]"
  end

  test "a Steam player has no pencil, no name sheet and cannot change the name" do
    player = accounts_players(:player)
    sign_in(player)

    get me_path(locale: :en)
    assert_select ".profile-band__name-edit", false
    assert_select "#me-name-sheet", false

    patch personalization_name_path(locale: :en), params: { name: "Other" }
    assert_equal I18n.t("errors.accounts.name_from_steam", locale: :en), flash[:alert]
    assert_not_equal "Other", player.reload.persona_name
  end

  test "a visitor cannot change a name" do
    patch personalization_name_path(locale: :en), params: { name: "Other" }

    assert_redirected_to home_path(locale: :en)
  end
end
