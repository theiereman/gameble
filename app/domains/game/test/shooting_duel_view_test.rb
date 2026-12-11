require "test_helper"
require "support/live_duels"
require_relative "support/shooting_duels"

# DuelView.for on a finished version-2 duel: what each seat reads back, and what stays on the server.
class Game::ShootingDuelViewTest < ActiveSupport::TestCase
  include LiveDuels
  include ShootingDuels

  setup do
    @lea = accounts_players(:player)
    deck_of(@lea, values: Array.new(8) { [ 5, 3 ] })
    @duel = play_out(as_shooting(start_practice(@lea)))
    @mine = Game::DuelView.for(@duel, seat_of(@duel, :challenger))
    @theirs = Game::DuelView.for(@duel, seat_of(@duel, :opponent))
  end

  test "the view holds the duel token and the seat's stream key and no other identifier" do
    text = @mine.inspect

    assert_includes text, @duel.token
    assert_not_includes text, seat_of(@duel, :opponent).stream_key
    assert_not_includes text, "card_season_id"
  end

  test "the life, the ending and the outcome follow the duel, and the journal lists the shots newest first" do
    assert_equal @duel.shots.reload.size, @mine.journal.size
    assert_equal @mine.journal.map(&:number).sort.reverse, @mine.journal.map(&:number)
    assert_equal [ @mine.mine.life, @mine.theirs.life ], [ @mine.journal.first.mine_life, @mine.journal.first.theirs_life ]
    assert_equal @duel.ending.to_sym, @mine.ending
    assert_equal({ "challenger" => %i[win loss], "opponent" => %i[loss win], "draw" => %i[draw draw] }.fetch(@duel.result), [ @mine.outcome, @theirs.outcome ])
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
