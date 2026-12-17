require "test_helper"
require_relative "../support/counting_rate_limit"
require_relative "../support/steam_sign_in"
require_relative "../support/squad_fixtures"

class SquadMembersControllerTest < ActionDispatch::IntegrationTest
  include CountingRateLimit
  include SteamSignIn
  include SquadFixtures

  FRAME = { "Turbo-Frame" => "squad-member" }.freeze

  setup do
    @world = build_squad_world
    @squad = @world.public_squad
    @leader, @member = @world.public_members.first(2)
    @free = accounts_players(:player)
  end

  def member_path(player, squad: @squad) = squad_member_path(locale: :fr, token: squad.token, member_token: player.token)

  test "a member's rows open each member's sheet, a viewer outside the squad keeps the profile links" do
    sign_in(@member)
    get squad_path(locale: :fr, token: @squad.token)

    assert_select "a.war-roster__opener[href=?][data-bottom-sheet-opens=squad-member-sheet][aria-haspopup=dialog]", member_path(@world.public_members.third)
    assert_select ".war-roster__opener a", 0
    assert_select "dialog#squad-member-sheet turbo-frame#squad-member[target=_top]"

    sign_in(@free)
    get squad_path(locale: :fr, token: @squad.token)

    assert_select "a.war-roster__opener", 0
    assert_select "dialog#squad-member-sheet", 0
    assert_select ".war-roster__member a.player-name--linked[href=?]", brother_path(locale: :fr, token: @member.token)
  end

  test "the leader's sheet on another member offers the hand-over and the removal, each behind a dialog that opens on its safe button" do
    sign_in(@leader)

    get member_path(@member), headers: FRAME

    assert_response :success
    assert_select "turbo-frame#squad-member" do
      assert_select "h2[data-bottom-sheet-arrival]", @member.persona_name
      assert_select ".friend-profile__count", "Membre"
      assert_select "a[href=?]", brother_path(locale: :fr, token: @member.token), text: "Voir le profil"
      assert_select "button[aria-label=?][data-dialog-opener-dialog-value=?]", "Passer le rôle à #{@member.persona_name}", "squad-leadership-#{@member.token}"
      assert_select "button[aria-label=?][data-dialog-opener-dialog-value=?]", "Exclure #{@member.persona_name}", "squad-removal-#{@member.token}"
      assert_select "dialog#squad-removal-#{@member.token}[aria-describedby=?]", "squad-removal-#{@member.token}-text" do
        assert_select ".modal__title", "Exclure #{@member.persona_name} ?"
        assert_select "p#squad-removal-#{@member.token}-text", "#{@member.persona_name} quitte l'escouade."
        assert_select "form[action=?] input[name=member][value=?]", squad_removal_path(locale: :fr, token: @squad.token), @member.token
        assert_select "button[autofocus]", "Annuler"
      end
      assert_select "dialog#squad-leadership-#{@member.token} button[autofocus]", "Annuler"
    end
  end

  test "the removal dialog names the lost war capsule for a member on the running war's roster" do
    monday = Time.current.utc.beginning_of_week
    Game::Squads::StartRound.new.call(starts_at: monday).value!
    Game::Squads::PairWar.new.call(squad_a: @squad, squad_b: @world.full_squad, starts_at: monday).value!
    sign_in(@leader)

    get member_path(@member), headers: FRAME

    assert_select "p#squad-removal-#{@member.token}-text", "#{@member.persona_name} ne recevra pas la capsule de la guerre en cours."
  end

  test "a member's sheet, and the leader's own, hold the profile link only; the page works without the app's script" do
    sign_in(@member)
    get member_path(@leader)

    assert_response :success
    assert_select "section.sheet-page turbo-frame#squad-member"
    assert_select ".friend-profile__count", "Chef d'escouade"
    assert_select "turbo-frame#squad-member dialog", 0

    sign_in(@leader)
    get member_path(@leader), headers: FRAME
    assert_select "dialog", 0
  end

  test "only a member opens a sheet, and a player outside the squad's members answers 404" do
    sign_in(@free)
    get member_path(@member), headers: FRAME
    assert_response :forbidden

    sign_in(@member)
    get member_path(@world.full_members.first), headers: FRAME
    assert_response :not_found
    assert_select "turbo-frame#squad-member h2", "Ce joueur ne fait plus partie de l'escouade."

    get member_path(@member, squad: @world.dissolved_squad)
    assert_response :not_found
  end

  test "the leader removes a member and lands on the members with the toast" do
    sign_in(@leader)

    post squad_removal_path(locale: :fr, token: @squad.token), params: { member: @member.token }

    assert_redirected_to squad_path(locale: :fr, token: @squad.token)
    assert_equal "Membre exclu", flash[:toast_title]
    assert_equal "#{@member.persona_name} ne fait plus partie de l'escouade.", flash[:notice]
    assert_nil Game::SquadMembership.squad_of(@member)
  end

  test "a member who is not the leader cannot remove, and removing a stranger is refused with its reason" do
    sign_in(@member)
    post squad_removal_path(locale: :fr, token: @squad.token), params: { member: @world.public_members.third.token }
    assert_response :forbidden

    sign_in(@leader)
    post squad_removal_path(locale: :fr, token: @squad.token), params: { member: @free.token }
    assert_equal I18n.t("errors.game.not_a_member", locale: :fr), flash[:alert]
  end

  test "removals are limited per minute" do
    sign_in(@free)

    with_counting_rate_limit(SquadRemovalsController) { 31.times { post squad_removal_path(locale: :fr, token: "a" * 24) } }

    assert_equal I18n.t("squads.removal.throttled", locale: :fr), flash[:alert]
  end
end
