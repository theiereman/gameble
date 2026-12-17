require "test_helper"
require_relative "../support/squad_fixtures"
require_relative "../support/friendships"

class Game::SquadsToJoinTest < ActiveSupport::TestCase
  include SquadFixtures
  include Friendships

  setup do
    @world = build_squad_world
    @outsider = stranger(1)
    @dawn_founder = stranger(2)
    @dawn = found_squad("Aube", [ @dawn_founder ], "public")
  end

  test "the open squads are the public ones with a free seat, by name without a friend in them" do
    rows = Game::Squads::SquadsToJoin.open_to(@outsider, limit: 3)

    assert_equal [ "Aube", "Les Veilleurs" ], rows.map { it.squad.name }
    assert_equal [ 1, 4 ], rows.map(&:members)
    assert_equal [ true, true ], rows.map(&:joinable?)
    assert_equal [ [], [] ], rows.map(&:friends)
  end

  test "a friend's squad comes first, and the limit keeps only the first ones" do
    friend = @world.public_members.second
    make_friends(@outsider, friend)

    rows = Game::Squads::SquadsToJoin.open_to(@outsider, limit: 1)

    assert_equal [ "Les Veilleurs" ], rows.map { it.squad.name }
    assert_equal [ friend ], rows.sole.friends
  end

  test "a squad that removed the player is not open to them" do
    Game::SquadExclusion.create!(squad: @dawn, player_id: @outsider.id)

    assert_equal [ "Les Veilleurs" ], Game::Squads::SquadsToJoin.open_to(@outsider, limit: 3).map { it.squad.name }
  end

  test "the friends' squads list each squad a visible friend sits in, most friends first, joinable only where a seat is free and the door open" do
    @world.public_members.first(2).each { make_friends(@outsider, it) }
    make_friends(@outsider, @world.private_members.first)
    hidden = @world.full_members.first
    hidden.update!(visibility: :private)
    make_friends(@outsider, hidden)

    rows = Game::Squads::SquadsToJoin.of_friends(@outsider)

    assert_equal [ "Les Veilleurs", "Cercle Secret" ], rows.map { it.squad.name }
    assert_equal [ 2, 1 ], rows.map { it.friends.size }
    assert_equal [ true, false ], rows.map(&:joinable?)
    assert_equal [ false, true ], rows.map(&:private?)
  end

  test "a player's own squad is left out of their friends' squads, and nothing is joinable while they sit in one" do
    member = @world.public_members.last
    make_friends(member, @world.public_members.first)
    make_friends(member, @dawn_founder)

    rows = Game::Squads::SquadsToJoin.of_friends(member)

    assert_equal [ "Aube" ], rows.map { it.squad.name }
    assert_not rows.sole.joinable?
  end

  test "one squad reads its members and is joinable only by a player in no squad" do
    assert Game::Squads::SquadsToJoin.of(@world.public_squad, @outsider).joinable?
    assert_not Game::Squads::SquadsToJoin.of(@world.public_squad, nil).joinable?
    assert_not Game::Squads::SquadsToJoin.of(@world.public_squad, @world.full_members.first).joinable?

    full = Game::Squads::SquadsToJoin.of(@world.full_squad, @outsider)
    assert full.full?
    assert_not full.joinable?
    assert_equal 5, full.members
  end
end
