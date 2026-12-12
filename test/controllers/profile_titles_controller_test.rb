require "test_helper"
require_relative "../support/active_titles"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/catalog/test/support/catalog_sets"
require_relative "../../app/domains/game/test/support/player_states"
require_relative "../../app/domains/game/test/support/set_tiers"

class ProfileTitlesControllerTest < ActionDispatch::IntegrationTest
  include ActiveTitles
  include SteamSignIn
  include CatalogSets
  include PlayerStates
  include SetTiers

  setup do
    @player = accounts_players(:player)
    wear_post(@player)
  end

  def stored = title_display_of(@player)

  test "a visitor is sent to sign in" do
    patch personalization_title_path(locale: :en), params: { title: "none" }

    assert_response :redirect
    assert_equal "post", stored
  end

  test "choosing no title stores it and shows its toast, the band and the opener then empty" do
    sign_in(@player)

    patch personalization_title_path(locale: :fr), params: { title: "none" }

    assert_redirected_to me_path(locale: :fr)
    assert_equal "none", stored
    follow_redirect!
    assert_select ".toast", /Titre retiré/
    assert_select ".profile-band .profile-title", false
    assert_select "#me-title-sheet button[type=button][aria-current=true]", "Aucun titre"
  end

  test "choosing the post again shows it with its toast in the band and the sheet" do
    Game::ChooseTitleDisplay.new.call(player: @player, display: "none").value!
    sign_in(@player)

    patch personalization_title_path(locale: :en), params: { title: "post" }

    assert_equal "post", stored
    follow_redirect!
    assert_select ".toast", /Title equipped/
    assert_select ".toast", /Junior Archivist/
    assert_select ".profile-band .profile-band__title", "Junior Archivist"
    assert_select ".me-customize a[href='#me-title-sheet'][autofocus] .profile-title", "Junior Archivist"
    assert_select "#me-title-sheet button[type=button][aria-current=true]", "My post: Junior Archivist"
  end

  test "a moderator wears the staff title" do
    moderator = accounts_players(:moderator)
    sign_in(moderator)

    patch personalization_title_path(locale: :fr), params: { title: "staff" }

    follow_redirect!
    assert_select ".toast", /Officier/
    assert_select ".profile-band .profile-band__title", "Officier"
  end

  test "an unknown display or a staff title for a player is refused and changes nothing" do
    sign_in(@player)

    assert_no_difference -> { Rails.configuration.event_store.read.count } do
      patch personalization_title_path(locale: :en, format: :json), params: { title: "bogus" }
      assert_response :unprocessable_content
      assert_equal "unknown_title", response.parsed_body.dig("error", "code")

      patch personalization_title_path(locale: :en, format: :json), params: { title: "staff" }
      assert_response :unprocessable_content
      assert_equal "not_staff", response.parsed_body.dig("error", "code")
    end

    assert_equal "post", stored
  end
end
