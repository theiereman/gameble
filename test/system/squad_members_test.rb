require "application_system_test_case"
require_relative "../support/squad_fixtures"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/friendships"

class SquadMembersTest < ApplicationSystemTestCase
  include SquadFixtures
  include SteamSignIn
  include Friendships

  setup do
    @world = build_squad_world
    @squad = @world.public_squad
    @leader = @world.public_members.first
  end

  test "the leader opens a member from MEMBRES to remove them, then another to hand over the role, each confirmation opening on its safe button" do
    removed, successor = @world.public_members.last, @world.public_members.second
    sign_in_browser(@leader.steam_id)
    visit squad_path(locale: :en, token: @squad.token)

    click_on removed.persona_name
    within("dialog#squad-member-#{removed.token}[open]") do
      assert_selector "h2", text: removed.persona_name
      click_on "Remove"
    end
    within("dialog#squad-removal-#{removed.token}[open]") do
      assert_text "#{removed.persona_name} leaves the squad."
      assert_equal "Cancel", evaluate_script("document.activeElement.textContent").strip
      click_on "Remove"
    end
    assert_selector ".toast", text: /member removed/i
    assert_selector ".war-roster__table tbody tr", count: 3

    click_on successor.persona_name
    within("dialog#squad-member-#{successor.token}[open]") { click_on "Hand over" }
    within("dialog#squad-leadership-#{successor.token}[open]") do
      assert_equal "Cancel", evaluate_script("document.activeElement.textContent").strip
      click_on "Hand over the role"
    end
    assert_selector ".toast", text: /role handed over/i
    assert_selector ".war-roster__table tbody tr:first-child", text: /#{successor.persona_name}\s*Squad leader/
  end

  test "the leader invites a friend from the members, the row reads Invited, and the friend joins from the squad page" do
    friend = stranger(7)
    friend.update!(persona_name: "Recruit")
    make_friends(@leader, friend)
    sign_in_browser(@leader.steam_id)
    visit squad_path(locale: :en, token: @squad.token)

    click_on "Invite"
    within("dialog#squad-invite-sheet[open]") do
      within(".squad-invite__row", text: "Recruit") { click_on "Invite" }
      assert_selector ".squad-invite__row", text: /Recruit.*Invited/m
    end

    using_session("friend") do
      sign_in_browser(friend.steam_id)
      visit squad_path(locale: :en, token: @squad.token)
      within(".squad__answer") do
        assert_button "Dismiss"
        click_on "Join"
      end
      assert_selector ".toast", text: /squad joined/i
      assert_selector ".war-roster__table tbody tr", count: 5
    end
  end
end
