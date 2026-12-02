require "test_helper"
require_relative "../../support/shooting_duels"

# DuelView.for on a version-2 duel: what each seat sees, and what stays on the server.
class Game::ShootingDuelViewTest < ActiveSupport::TestCase
  include ShootingDuels

  setup do
    @lea = accounts_players(:player)
    shooting_deck(@lea)
    @duel = rig(start_practice(@lea), challenger: [ [ 6, 2 ], [ 5, 3 ], [ 4, 4 ], [ 3, 5 ], [ 7, 1 ], [ 8, 1 ], [ 2, 2 ], [ 9, 1 ] ],
      opponent: [ [ 5, 5 ], [ 4, 3 ], [ 6, 2 ], [ 3, 3 ], [ 9, 9 ], [ 8, 8 ], [ 7, 7 ], [ 1, 1 ] ])
    @mine = Game::DuelView.for(@duel, seat_of(@duel, :challenger))
    @theirs = Game::DuelView.for(@duel, seat_of(@duel, :opponent))
  end

  test "a seat sees its own hand and queue in order, the other hand, and only the count of the other queue" do
    assert_equal [ 0, 1, 2, 3 ], @mine.mine.hand.map(&:index)
    assert_equal [ 4, 5, 6, 7 ], @mine.mine.queue.map(&:index)
    assert_equal [ 0, 1, 2, 3 ], @mine.theirs.hand.map(&:index)
    assert_equal [ [], 4 ], [ @mine.theirs.queue, @mine.theirs.queue_count ]
    assert_equal [ 5, 4, 6, 3 ], @mine.theirs.hand.map(&:attack)
  end

  test "the view holds the duel token and the seat's stream key and no other identifier" do
    text = @mine.inspect

    assert_includes text, @duel.token
    assert_includes text, seat_of(@duel, :challenger).stream_key
    assert_not_includes text, seat_of(@duel, :opponent).stream_key
    assert_not_includes text, "card_season_id"
  end

  test "on its shot a seat holds the figures of every hand card against every front row card, the other seat holds none" do
    figures = @mine.options.find { it.card == 0 && it.target == 1 }

    assert_equal 12, @mine.options.size
    assert_equal [ Rational(6, 9), 3, 2 ], [ figures.chance, figures.damage, figures.riposte ]
    assert_empty @theirs.options
    assert_predicate @mine, :my_turn?
    assert_not_predicate @theirs, :my_turn?
  end

  test "the life, the ending and the outcome follow the duel, and the journal lists the shots newest first" do
    shoot(@lea, @duel, card: 0, target: 0)
    Game::PlayBotShot.new.call(token: @duel.token, move_number: @duel.reload.move_number)
    view = Game::DuelView.for(@duel.reload, seat_of(@duel, :challenger))

    assert_equal [ 2, 2 ], [ view.journal.size, view.journal.map(&:number).first ]
    assert_equal [ true, false ], view.journal.map(&:mine).reverse
    assert_equal [ view.mine.life, view.theirs.life ], [ view.journal.first.mine_life, view.journal.first.theirs_life ]
    assert_nil view.outcome
    assert_not_predicate view, :over?
  end

  test "a seat of another duel is refused" do
    other = Game::Duel.create!(state: "challenged")
    seat = Game::DuelSeat.create!(duel: other, role: "challenger", player_id: @lea.id, status: "left")

    assert_raises(ArgumentError) { Game::DuelView.for(@duel, seat) }
  end

  test "a version-1 duel still reads through its own view" do
    duel = Game::Duel.create!(state: "challenged")
    seat = Game::DuelSeat.create!(duel:, role: "challenger", player_id: @lea.id, status: "left")

    assert_kind_of Game::VersionOneDuelView, Game::DuelView.for(duel, seat)
  end
end
