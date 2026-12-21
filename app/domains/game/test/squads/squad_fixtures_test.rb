require "test_helper"
require "support/squad_fixtures"

class Game::Squads::SquadFixturesTest < ActiveSupport::TestCase
  include SquadFixtures

  setup { @world = build_squad_world }

  test "the squads the later tests reuse hold the sizes their names say" do
    assert_equal 4, @world.public_squad.members.count
    assert_equal Game::Squads::MAX_MEMBERS, @world.full_squad.members.count
    assert_not @world.private_squad.public?
    assert @world.dissolved_squad.dissolved?
    assert_equal 0, @world.dissolved_squad.members.count
  end

  test "the private-profile player has a private profile and the banned one is banned" do
    assert @world.private_profile.visibility_private?
    assert @world.banned.banned?
  end

  test "every fixture crest and name is one the rules accept" do
    Game::Squad.find_each do |squad|
      assert Game::Squads::NameKey.valid?(squad.name)
      assert Game::Squads::Crest.valid?(shape: squad.crest_shape, pattern: squad.crest_pattern, color_1: squad.crest_color_1, color_2: squad.crest_color_2, icon: squad.crest_icon, icon_color: squad.crest_icon_color)
    end
  end

  test "active squad members have a recent daily bonus claim, one has not" do
    active = Game::DailyBonusClaim.of_active_members(Time.current).pluck(:player_id)

    assert_includes active, @world.public_members.first.id
    assert_not_includes active, @world.private_members.last.id
  end

  test "squadmates of a fixture squad are connected, other players are not" do
    first, second = @world.public_members

    assert Game::Connections.connected?(first, second)
    assert_not Game::Connections.connected?(first, @world.full_members.first)
  end

  test "every squad failure code has a message in each locale" do
    codes = %i[squad_not_found squad_dissolved squad_private squad_full already_in_squad profile_private not_leader not_in_squad
      leader_must_hand_over not_a_member invalid_squad_name invalid_squad_visibility squad_name_taken squad_name_hidden
      removed_from_squad not_a_friend invitee_in_squad too_many_invitations already_invited invitation_not_found invitation_closed invalid_answer]

    %i[en fr].each do |locale|
      I18n.with_locale(locale) do
        codes.each { assert_not_includes Game::Squads::CreateSquad.failure_message(it), "translation missing", "#{locale} #{it}" }
      end
    end
  end
end
