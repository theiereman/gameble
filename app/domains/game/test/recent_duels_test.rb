require "test_helper"
require_relative "support/lanes_duels"

module Game
  class RecentDuelsTest < ActiveSupport::TestCase
    include LanesDuels

    setup { befriended_with_decks }

    test "a finished lanes duel is listed, a lapsed one not" do
      end_duel(challenge_of(:lanes))
      finished = end_duel(duel_of(:lanes))

      results = RecentDuels.call(@lea)

      assert_equal [ [ finished.token, :win, @hugo.id ] ], results.map { [ it.token, it.outcome, it.opponent_id ] }
      assert_equal [ [ finished.ending.to_sym, finished.challenger_score, finished.opponent_score ] ], results.map { [ it.ending, it.score, it.opponent_score ] }
    end
  end
end
