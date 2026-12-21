require "test_helper"
require_relative "../support/counting_rate_limit"
require_relative "../support/steam_sign_in"
require_relative "../support/squad_fixtures"
require_relative "../../app/domains/game/test/support/friendships"

class SquadInvitationsControllerTest < ActionDispatch::IntegrationTest
  include CountingRateLimit
  include SteamSignIn
  include SquadFixtures
  include Friendships

  setup do
    @world = build_squad_world
    @squad = @world.public_squad
    @leader, @member = @world.public_members.first(2)
    @friend = accounts_players(:player)
    @friend.update!(persona_name: "Léa")
    make_friends(@leader, @friend)
  end

  def invite(invitee = @friend, **options) = post(squad_invitations_path(locale: :fr, token: @squad.token), params: { invitee: invitee.token }, **options)

  test "under the members the leader of a squad with a free seat has Inviter, opening the sheet of the friends who can join" do
    make_friends(@leader, @world.full_members.first)
    sign_in(@leader)

    get squad_path(locale: :fr, token: @squad.token)

    assert_select ".squad__invite button[data-dialog-opener-dialog-value=squad-invite-sheet]", "Inviter"
    assert_select "dialog#squad-invite-sheet" do
      assert_select ".modal__title", "Inviter dans Les Veilleurs"
      assert_select ".squad-invite__row", 1
      assert_select "li#squad-invite-#{@friend.token}" do
        assert_select ".squad-invite__name", "Léa"
        assert_select "form[action=?] input[name=invitee][value=?]", squad_invitations_path(locale: :fr, token: @squad.token), @friend.token
        assert_select "button[aria-label=?]", "Inviter Léa", text: "Inviter"
      end
    end
  end

  test "an invited friend reads Invité, a leader without friends to invite reads the empty line, a member and a full squad's leader see no Inviter" do
    Game::Squads::InviteToSquad.new.call(player: @leader, invitee_token: @friend.token).value!
    sign_in(@leader)
    get squad_path(locale: :fr, token: @squad.token)
    assert_select "li#squad-invite-#{@friend.token} .squad-invite__done", "Invité"

    unfriend!(@leader, @friend)
    get squad_path(locale: :fr, token: @squad.token)
    assert_select "dialog#squad-invite-sheet", text: /Aucun ami à inviter\./

    sign_in(@member)
    get squad_path(locale: :fr, token: @squad.token)
    assert_select ".squad__invite", 0

    sign_in(@world.full_members.first)
    get squad_path(locale: :fr, token: @world.full_squad.token)
    assert_select ".squad__invite", 0
  end

  test "Inviter turns the row to Invité in place" do
    sign_in(@leader)

    invite(headers: { "Accept" => "text/vnd.turbo-stream.html, text/html" })

    assert_equal Mime[:turbo_stream], response.media_type
    assert_select "turbo-stream[action=replace][target=?] template .squad-invite__done", "squad-invite-#{@friend.token}", text: "Invité"
    assert Game::Squads::PendingInvitation.for(@squad, @friend)
  end

  test "without the stream the invitation lands back on the squad page" do
    sign_in(@leader)

    invite

    assert_redirected_to squad_path(locale: :fr, token: @squad.token)
  end

  test "a member cannot invite, and inviting a stranger is refused with its reason" do
    sign_in(@member)
    invite
    assert_response :forbidden

    sign_in(@leader)
    invite(@world.private_profile)
    assert_redirected_to squad_path(locale: :fr, token: @squad.token)
    assert_equal I18n.t("errors.game.not_a_friend", locale: :fr), flash[:alert]
  end

  test "an invitee reads Rejoindre and Ignorer on the squad's head, and joins" do
    Game::Squads::InviteToSquad.new.call(player: @leader, invitee_token: @friend.token).value!
    @squad.update!(visibility: "private")
    sign_in(@friend)

    get squad_path(locale: :fr, token: @squad.token)
    assert_select ".squad__answer" do
      assert_select "form[action=?] input[name=answer][value=accept]", squad_invitation_answer_path(locale: :fr, token: @squad.token)
      assert_select "button[aria-label=?]", "Rejoindre Les Veilleurs", text: "Rejoindre"
      assert_select "button", text: "Ignorer"
    end

    post squad_invitation_answer_path(locale: :fr, token: @squad.token), params: { answer: "accept" }
    assert_redirected_to squad_path(locale: :fr, token: @squad.token)
    assert_equal "Escouade rejointe", flash[:toast_title]
    assert_equal @squad, Game::SquadMembership.squad_of(@friend)
  end

  test "an invitee who ignores stays out, silently, and an answer with no invitation left is refused" do
    Game::Squads::InviteToSquad.new.call(player: @leader, invitee_token: @friend.token).value!
    sign_in(@friend)

    post squad_invitation_answer_path(locale: :fr, token: @squad.token), params: { answer: "ignore" }
    assert_redirected_to squad_path(locale: :fr, token: @squad.token)
    assert_not_equal I18n.t("squads.join.text", name: @squad.name, locale: :fr), flash[:notice]
    assert_nil Game::SquadMembership.squad_of(@friend)

    get squad_path(locale: :fr, token: @squad.token)
    assert_select ".squad__answer", 0

    post squad_invitation_answer_path(locale: :fr, token: @squad.token), params: { answer: "accept" }
    assert_equal I18n.t("errors.game.invitation_closed", locale: :fr), flash[:alert]
  end

  test "an unknown answer is refused with its reason" do
    Game::Squads::InviteToSquad.new.call(player: @leader, invitee_token: @friend.token).value!
    sign_in(@friend)

    post squad_invitation_answer_path(locale: :fr, token: @squad.token), params: { answer: "maybe" }

    assert_equal I18n.t("errors.game.invalid_answer", locale: :fr), flash[:alert]
  end

  test "invitations and answers are limited per minute" do
    sign_in(@member)
    token = "a" * 24
    limited = [
      [ SquadInvitationsController, "squads.invite.throttled", -> { post squad_invitations_path(locale: :fr, token:) } ],
      [ SquadInvitationAnswersController, "squads.invitation.throttled", -> { post squad_invitation_answer_path(locale: :fr, token:) } ]
    ]

    limited.each do |controller, key, request|
      with_counting_rate_limit(controller) { 31.times { instance_exec(&request) } }

      assert_equal I18n.t(key, locale: :fr), flash[:alert], controller.name
    end
  end
end
