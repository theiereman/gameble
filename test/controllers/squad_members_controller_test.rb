require "test_helper"
require_relative "../support/counting_rate_limit"
require_relative "../support/steam_sign_in"
require_relative "../support/squad_fixtures"

class SquadMembersControllerTest < ActionDispatch::IntegrationTest
  include CountingRateLimit
  include SteamSignIn
  include SquadFixtures

  setup do
    @world = build_squad_world
    @squad = @world.public_squad
    @leader, @member, @third = @world.public_members.first(3)
    @free = accounts_players(:player)
  end

  def member_path(player, squad: @squad) = squad_member_path(locale: :fr, token: squad.token, member_token: player.token)

  def frame_id(player) = "squad-member-profile-#{player.token}"

  def frame_of(player) = { "Turbo-Frame" => frame_id(player) }

  test "a member's rows open each other member's dialog, their own row opens nothing, and a viewer outside the squad keeps the profile links" do
    sign_in(@member)
    get squad_path(locale: :fr, token: @squad.token)

    assert_select "a.war-roster__opener[href=?][aria-haspopup=dialog][data-turbo-prefetch=false][data-dialog-opener-dialog-value=?]", member_path(@third), "squad-member-#{@third.token}"
    assert_select "a.war-roster__opener[href=?]", member_path(@member), 0
    assert_select ".war-roster__opener a", 0
    assert_select "dialog.modal.friend-dialog", 3
    assert_select "dialog#squad-member-#{@third.token}.friend-dialog[aria-label=?]", @third.persona_name do
      assert_select ".modal__title", "Membre"
      assert_select "turbo-frame##{frame_id(@third)}[src=?][loading=lazy][target=_top] .friend-profile__loading", member_path(@third)
    end
    assert_select "dialog#squad-member-#{@member.token}", 0

    sign_in(@free)
    get squad_path(locale: :fr, token: @squad.token)

    assert_select "a.war-roster__opener", 0
    assert_select "dialog.friend-dialog", 0
    assert_select ".war-roster__member a.player-name--linked[href=?]", brother_path(locale: :fr, token: @member.token)
  end

  test "the leader's dialog on another member reads as a friend profile, with the trade, Signaler alone in the more-actions menu, the two links, and the hand-over and the removal" do
    sign_in(@leader)

    get member_path(@member), headers: frame_of(@member)

    assert_response :success
    assert_no_match(/<html/, response.body)
    assert_select "turbo-frame##{frame_id(@member)}[target=_top] section.friend-profile" do
      assert_select "h2.friend-profile__name", @member.persona_name
      assert_select "svg.friend-profile__avatar"
      assert_select ".friend-profile__presence .friends__presence--offline", "Hors ligne"
      assert_select ".friend-profile__count", 1
      assert_select ".friend-profile__count", "Membre"
      assert_select ".friend-profile__actions" do
        assert_select ".friend-profile__trade a.button--primary[href=?]", new_trade_path(locale: :fr, friend: @member.token), "Échange"
        assert_select ".friend-profile__trade + .friends__more" do
          assert_select "#squad-member-actions-#{@member.token}.friends__menu[popover]"
          assert_select "button.friends__menu-item", 1
          assert_select "button.friends__menu-item[aria-label=?][data-dialog-opener-dialog-value=?]", "Signaler #{@member.persona_name}",
            "squad-member-report-#{@member.token}", "Signaler"
        end
        assert_select "a.friend-profile__view.friends__profile-link[href=?]", brother_path(locale: :fr, token: @member.token), "Voir le profil"
        assert_select "a.friend-profile__view.friends__collection-link[href=?]", brother_collection_path(locale: :fr, token: @member.token), "Voir la collection"
        assert_select "button.friend-profile__view.squad-member__lead[aria-label=?][data-dialog-opener-dialog-value=?]",
          "Nommer #{@member.persona_name} Chef d'escouade", "squad-leadership-#{@member.token}", "Nommer chef"
        assert_select "button.friend-profile__view.squad-member__lead[aria-label=?][data-dialog-opener-dialog-value=?]",
          "Exclure #{@member.persona_name}", "squad-removal-#{@member.token}", "Exclure"
      end
      assert_select "dialog#squad-member-report-#{@member.token} form[action=?] input[type=hidden][name=from][value=squad]",
        brother_report_path(locale: :fr, token: @member.token)
      assert_select "dialog#squad-removal-#{@member.token}[aria-describedby=?]", "squad-removal-#{@member.token}-text" do
        assert_select ".modal__title", "Exclure #{@member.persona_name} ?"
        assert_select "p#squad-removal-#{@member.token}-text", "#{@member.persona_name} quitte l'escouade."
        assert_select "form[action=?] input[name=member][value=?]", squad_removal_path(locale: :fr, token: @squad.token), @member.token
        assert_select "button[autofocus]", "Annuler"
      end
      assert_select "dialog#squad-leadership-#{@member.token} button[autofocus]", "Annuler"
    end
  end

  test "while the squad is at war the dialog shows the member's three counters, and the removal names the lost war capsule" do
    monday = Time.current.utc.beginning_of_week
    Game::Squads::StartRound.new.call(starts_at: monday).value!
    Game::Squads::PairWar.new.call(squad_a: @squad, squad_b: @world.full_squad, starts_at: monday).value!
    sign_in(@leader)

    get member_path(@member), headers: frame_of(@member)

    assert_select ".friend-profile__count", 2
    assert_select ".friend-profile__count", /\ADuels 0\s*·\s*Capsules 0\s*·\s*Marché 0\z/
    assert_select "p#squad-removal-#{@member.token}-text", "#{@member.persona_name} ne recevra pas la capsule de la guerre en cours."
  end

  test "a member's dialog on another holds the trade, the report and the links but not the leader's row; the page works without the app's script" do
    sign_in(@member)

    get member_path(@leader)

    assert_response :success
    assert_select "main turbo-frame##{frame_id(@leader)}[target=_top]" do
      assert_select ".friend-profile__count", "Chef d'escouade"
      assert_select ".friend-profile__trade a.button--primary", "Échange"
      assert_select "button.friends__menu-item", "Signaler"
      assert_select "a.friends__profile-link", "Voir le profil"
      assert_select ".squad-member__lead", 0
      assert_select "dialog", 1
      assert_select "dialog#squad-member-report-#{@leader.token}"
    end
  end

  test "the leader's own profile holds the head and the links only" do
    sign_in(@leader)

    get member_path(@leader), headers: frame_of(@leader)

    assert_response :success
    assert_select ".friend-profile__count", "Chef d'escouade"
    assert_select "a.friends__profile-link", "Voir le profil"
    assert_select "section.friend-profile" do
      assert_select ".friend-profile__trade, .friends__more, .squad-member__lead, dialog", 0
    end
  end

  test "only a member opens a member, and a player outside the squad's members answers 404" do
    sign_in(@free)
    get member_path(@member), headers: frame_of(@member)
    assert_response :forbidden

    stranger = @world.full_members.first
    sign_in(@member)
    get member_path(stranger), headers: frame_of(stranger)
    assert_response :not_found
    assert_select "turbo-frame##{frame_id(stranger)}[target=_top] .friend-profile--unavailable h2", "Ce joueur ne fait plus partie de l'escouade."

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
