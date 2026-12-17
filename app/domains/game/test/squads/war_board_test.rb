require "test_helper"
require "support/game_packs"
require_relative "../support/squad_wars"

class Game::Squads::WarBoardTest < ActiveSupport::TestCase
  include GamePacks
  include SquadWars

  Front = Game::Squads::WarBoard::Front

  setup do
    build_war
    travel_to @monday + 2.days
  end

  test "the board lists both rosters, the leader first, with the figures WarFigures reads" do
    finish_war_duel(@ours.last, @theirs.first)
    open_capsules!(@theirs.last, 2, on: @monday + 1.day)

    board = Game::Squads::WarBoard.for(Game::SquadMembership.squad_of(@ours.first))

    assert_equal [ @ours.first.id, @ours.last.id ], board.ours.members.map { it.player.id }
    assert board.ours.members.first.leader?
    assert_equal [ 1, 0 ], [ board.front(:duels).ours, board.front(:duels).theirs ]
    assert_equal [ 0, 2 ], [ board.front(:capsules).ours, board.front(:capsules).theirs ]
    assert_equal [ 1, 1 ], [ board.fronts_won, board.fronts_lost ]
    assert_equal :capsules, board.tiebreak
    assert_equal 1, board.figures_of(@ours.last.id).duels
  end

  test "a level war has no tiebreak line until the capsules or the sales revenue differ" do
    level = Game::Squads::WarBoard::Board.new(war: @war, settling: false, ours: nil, theirs: nil,
      fronts: [ Front.new(kind: :duels, ours: 1, theirs: 0), Front.new(kind: :capsules, ours: 2, theirs: 2), Front.new(kind: :sales, ours: 0, theirs: 5) ])
    assert_equal :sales, level.tiebreak

    flat = Game::Squads::WarBoard::Board.new(war: @war, settling: false, ours: nil, theirs: nil,
      fronts: [ Front.new(kind: :duels, ours: 1, theirs: 0), Front.new(kind: :capsules, ours: 2, theirs: 2), Front.new(kind: :sales, ours: 5, theirs: 5) ])
    assert_nil flat.tiebreak
  end

  test "a front's bar share is the player's part of both counters, half when both are zero" do
    assert_equal 50, Front.new(kind: :duels, ours: 0, theirs: 0).share
    assert_equal 64, Front.new(kind: :duels, ours: 7, theirs: 4).share
  end

  test "a squad without a war reads as the no-squad, unpaired and war states of the panel" do
    free = create_player(steam_id: "76561197960287930")
    assert_equal :no_squad, Game::Squads::WarBoard.panel_for(free).state
    assert_equal :war, Game::Squads::WarBoard.panel_for(@ours.first).state

    Game::SquadWar.update_all(status: "settled")
    panel = Game::Squads::WarBoard.panel_for(@ours.first)
    assert_equal [ :unpaired, :odd ], [ panel.state, panel.reason ]
  end

  test "member rows carry zero counters for a member outside the roster or without a war" do
    squad = Game::SquadMembership.squad_of(@ours.first)
    rows = Game::Squads::MembersOf.call(squad)

    assert_equal [ [ 0, 0, 0 ] ] * 2, Game::Squads::WarBoard.member_rows(rows, nil).map { [ it.figures.duels, it.figures.capsules, it.figures.sales ] }
  end
end
