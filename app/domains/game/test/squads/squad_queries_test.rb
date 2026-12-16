require "test_helper"
require "support/squad_fixtures"

class Game::SquadQueriesTest < ActiveSupport::TestCase
  include SquadFixtures

  setup { @world = build_squad_world }

  test "a live squad is found by its token, a dissolved or unknown one is not" do
    assert_equal @world.public_squad, Game::Squads::SquadByToken.call(@world.public_squad.token)
    assert_nil Game::Squads::SquadByToken.call(@world.dissolved_squad.token)
    assert_nil Game::Squads::SquadByToken.call("nope")
    assert_nil Game::Squads::SquadByToken.call(nil)
  end

  test "the directory lists public live squads, free seats first" do
    rows = Game::Squads::Directory.call

    assert_equal [ "Les Veilleurs", "Garde Pleine" ], rows.map { it.squad.name }
    assert_equal [ 4, 5 ], rows.map(&:members)
    assert_equal [ false, true ], rows.map(&:full?)
    assert_equal [ 0, 0 ], rows.map(&:wins)
  end

  test "the members read leader first, then by arrival, without a banned player" do
    squad = @world.public_squad
    older = @world.public_members.last
    Game::SquadMember.find_by!(player_id: older.id).update!(joined_at: 10.days.ago)
    ban_straight!([ @world.public_members.second.id ])

    rows = Game::Squads::MembersOf.call(squad)

    assert_equal [ @world.public_members.first, older, @world.public_members.third ], rows.map(&:player)
    assert_equal [ true, false, false ], rows.map(&:leader?)
    assert_equal 4, Game::Squads::MembersOf.count(squad)
  end

  test "the crests of a list of players are read in one query, none for a player outside a live squad" do
    members = @world.public_members + [ @world.private_members.first, @world.former_leader, @world.private_profile ]

    crests = assert_queries_count(1) { Game::Squads::CrestsOf.for(members) }

    assert_equal members.first(5).map(&:id).sort, crests.keys.sort
    assert_equal [ "Les Veilleurs" ], crests.values_at(*@world.public_members.map(&:id)).map(&:name).uniq
    assert_equal "Cercle Secret", crests.fetch(@world.private_members.first.id).name
    assert_equal @world.public_squad.token, crests.fetch(@world.public_members.first.id).token
    assert_equal @world.public_squad.crest_icon, crests.fetch(@world.public_members.first.id).crest_icon
    assert_empty Game::Squads::CrestsOf.for([])
    assert_empty Game::Squads::CrestsOf.for([ nil ])
  end

  test "the name shown is the squad's name" do
    assert_equal "Cercle Secret", Game::Squads::DisplayName.for(@world.private_squad, nil)
  end

  test "the name rules refuse a short and a long name" do
    assert_equal :too_short, Game::Squads::NameRules.refusal(" ab ")
    assert_equal :too_long, Game::Squads::NameRules.refusal("x" * 25)
    assert_nil Game::Squads::NameRules.refusal("abc")
  end
end
