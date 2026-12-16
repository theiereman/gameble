require "test_helper"
require "support/game_packs"
require "support/squad_fixtures"

class Game::Squads::NameForReportTest < ActiveSupport::TestCase
  include SquadFixtures

  setup do
    @world = build_squad_world
    @outsider = @world.private_profile.tap { it.update!(visibility: :public) }
  end

  def named(reporter, squad) = Game::Squads::NameForReport.call(reporter, squad.token)

  test "a public squad's name is reported with its leader and its text" do
    subject = named(@outsider, @world.public_squad).value!

    assert_equal [ @world.public_members.first, @world.public_squad.token, "Les Veilleurs" ], [ subject.player, subject.token, subject.text ]
  end

  test "a private squad is reportable by a member or by someone holding a pending invitation, not by an outsider" do
    squad = @world.private_squad
    assert_equal :squad_not_found, named(@outsider, squad).failure
    assert named(@world.private_members.second, squad).success?

    Game::SquadInvitation.create!(squad:, inviter_id: squad.leader_id, invitee_id: @outsider.id, status: "pending", expires_at: 1.day.from_now)
    assert named(@outsider, squad).success?
  end

  test "a dissolved squad, an unknown token, nobody and a hidden name are not found" do
    assert_equal :squad_not_found, named(@outsider, @world.dissolved_squad).failure
    assert_equal :squad_not_found, Game::Squads::NameForReport.call(@outsider, "x" * 24).failure
    assert_equal :squad_not_found, Game::Squads::NameForReport.call(nil, @world.public_squad.token).failure

    @world.public_squad.update_columns(name_review: "flagged")
    assert_equal :squad_not_found, named(@outsider, @world.public_squad).failure
  end
end
