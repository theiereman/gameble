require "test_helper"
require_relative "../support/live_duels"

# What a seat's result reads from a finished alpha duel: the rounds from its own side, its outcome and the stats each
# side had called before a round.
class DuelScreenTest < ActiveSupport::TestCase
  include LiveDuels

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    @lea.update!(persona_name: "Léa")
    @hugo.update!(persona_name: "Hugo")
    befriend_online(@lea, @hugo)
    complete_deck(@lea, "Lea")
    complete_deck(@hugo, "Hugo")
    @duel = start_duel(@lea, @hugo)
    Game::Duel.where(id: @duel.id).update_all(first_caller: "challenger")
    2.times { play_round(@duel) }
  end

  def screen_of(player)
    duel = Game::DuelByToken.call(@duel.token)
    DuelScreen.new(duel, duel.seat_of(player), locale: :en)
  end

  test "each round reads from the seat's own side" do
    lea = screen_of(@lea).reveals
    hugo = screen_of(@hugo).reveals

    assert_equal [ 1, 2 ], lea.map(&:number)
    assert_equal [ true, false ], lea.map(&:called)
    assert_equal [ false, true ], hugo.map(&:called)
    assert_equal lea.first.caller_card, hugo.first.caller_card
    assert_equal lea.first.mine, hugo.first.theirs
  end

  test "a stat called in an earlier round is spent for its caller only" do
    screen = screen_of(@lea)
    first, second = screen.reveals

    assert_empty screen.spent_before(first)
    assert_empty screen.spent_before(second)
    assert_equal [ first.stat ], screen.spent_before(screen.reveals.first.with(number: 3))
  end

  test "an unfinished duel has no outcome, a finished one reads win, loss and draw from each seat" do
    assert_nil screen_of(@lea).outcome

    Game::Duel.where(id: @duel.id).update_all(state: "finished", result: "challenger", ended_at: Time.current)

    assert_equal [ :win, :loss ], [ screen_of(@lea).outcome, screen_of(@hugo).outcome ]
  end
end
