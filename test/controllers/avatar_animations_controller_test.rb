require "test_helper"
require_relative "../support/steam_sign_in"

class AvatarAnimationsControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn

  setup { @player = accounts_players(:player) }

  def grant = Game::GrantSupporter.new.call(staff: accounts_players(:administrator), player: @player).value!

  test "a visitor is sent to sign in" do
    patch personalization_avatar_animation_path(locale: :en), params: { animated: "on" }

    assert_response :redirect
    assert_not Game::AnimatedAvatar.call(@player)
  end

  test "a player without the VIP badge sees the switch locked, a link to the donation page, and every avatar still" do
    sign_in(@player)

    get me_path(locale: :fr)

    assert_select "#me-avatar-sheet .me-animation__label", /Avatar animé/
    assert_select "#me-avatar-sheet .me-animation__hint", /Réservé aux membres VIP/
    assert_select "#me-avatar-sheet a.me-animation__locked[href=?][target=_blank]", ExternalLinksHelper::DONATION_URL, /Désactivé/
    assert_select "#me-avatar-sheet button[name=animated]", false
    assert_select "#me-avatar-sheet .me-avatar-preview__image", 3
    assert_select ".avatar-frame", false
    assert_select "[style]", false
  end

  test "a player without the VIP badge who asks for the animation is refused" do
    sign_in(@player)

    patch personalization_avatar_animation_path(locale: :en, format: :json), params: { animated: "on" }

    assert_response :unprocessable_content
    assert_equal "supporter_required", response.parsed_body.dig("error", "code")
    assert_not Game::AnimatedAvatar.call(@player)
  end

  test "a VIP player turns the animation on: the avatar moves in the band, the top bar and the sheet, which stays open" do
    grant
    sign_in(@player)

    get me_path(locale: :en)
    assert_select "#me-avatar-sheet button[name=animated][value=off][aria-pressed=true]"
    assert_select ".avatar-frame", false

    patch personalization_avatar_animation_path(locale: :en), params: { animated: "on" }

    assert_redirected_to me_path(locale: :en)
    follow_redirect!
    assert_select "dialog#me-avatar-sheet[open]"
    assert_select "#me-avatar-sheet button[name=animated][value=on][aria-pressed=true]"
    assert_select ".profile-band__avatar .avatar-frame animate[attributeName=visibility]", minimum: 1
    assert_select ".player-chip__avatar .avatar-frame", minimum: 1
    assert_select "#me-avatar-sheet .me-avatar-preview__image .avatar-frame", minimum: 3
    assert_select "#me-avatar-sheet .me-avatar:not(.me-avatar--locked) .me-avatar__image .avatar-frame", minimum: 1
    assert_select "#me-avatar-sheet .me-avatar--locked .avatar-frame", false
    assert_select "[style]", false
  end

  test "an administrator finds the switch unlocked and shows no VIP badge beside the name" do
    sign_in(accounts_players(:administrator))

    get me_path(locale: :en)

    assert_select "#me-avatar-sheet button[name=animated][value=off][aria-pressed=true]"
    assert_select "#me-avatar-sheet a.me-animation__locked", false
    assert_select ".profile-band__name-row .supporter-badge", false

    Game::GrantSupporter.new.call(staff: accounts_players(:administrator), player: accounts_players(:administrator)).value!
    get me_path(locale: :en)
    assert_select ".profile-band__name-row .supporter-badge", 1
  end

  test "another player sees a VIP player's moving avatar, and a still one once the badge is gone" do
    grant
    Game::SetAvatarAnimation.new.call(player: @player, animated: true).value!
    sign_in(accounts_players(:moderator))

    get brother_path(locale: :en, token: @player.token)
    assert_select ".profile-band__avatar .avatar-frame", minimum: 1

    Game::RevokeSupporter.new.call(staff: accounts_players(:administrator), player: @player).value!

    get brother_path(locale: :en, token: @player.token)
    assert_select ".profile-band__avatar"
    assert_select ".profile-band__avatar .avatar-frame", false
  end
end
