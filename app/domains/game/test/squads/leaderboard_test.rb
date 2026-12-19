require "test_helper"
require_relative "../support/squad_wars"

class Game::SquadLeaderboardTest < ActiveSupport::TestCase
  include SquadWars

  setup do
    @world = build_squad_world
    build_war
    @war.update!(winner_side_id: @our_side.id)
    settle_wars!
  end

  test "squads rank by wars won, then by the fewest wars fought, then by name, a dissolved one left out" do
    rows = Game::Squads::Leaderboard.call(stranger(1))

    assert_equal [ "Escouade 0", "Cercle Secret", "Garde Pleine", "Les Veilleurs", "Escouade 1" ], rows.map { it.squad.name }
    assert_equal [ 1, 2, 3, 4, 5 ], rows.map(&:rank)
    assert_equal [ 1, 0, 0, 0, 0 ], rows.map(&:wins)
    assert_equal [ 1, 0, 0, 0, 1 ], rows.map(&:wars)
    assert_equal [ 2, 2, 5, 4, 2 ], rows.map(&:members)
  end

  test "a seat is offered only in a public squad with room, to a player in no squad, and a member sees their own squad" do
    outsider = Game::Squads::Leaderboard.call(stranger(1))
    member = Game::Squads::Leaderboard.call(@world.public_members.second)
    visitor = Game::Squads::Leaderboard.call(nil)

    assert_equal [ true, false, false, true, true ], outsider.map(&:joinable?)
    assert_equal [ false, true, false, false, false ], outsider.map(&:private?)
    assert_equal [ false ] * 5, member.map(&:joinable?)
    assert_equal [ false, false, false, true, false ], member.map(&:own?)
    assert_equal [ false ] * 10, visitor.map(&:joinable?) + visitor.map(&:own?)
  end
end
