require "test_helper"
require "support/duels"

# A player's wins, losses and draws, and their last ten results, read from finished duels and the player's own seat.
class Game::DuelRecordTest < ActiveSupport::TestCase
  include Duels

  LANES = Game::DuelRules.of_kind(:lanes)::VERSION

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    @third = accounts_players(:administrator)
  end

  def finished_duel(challenger: @lea, opponent: @hugo, result: "challenger", scores: [ 6, 4 ], ended_at: Time.current,
    rules_version: Game::DuelRules.shooting::VERSION, mode: "live", ending: nil)
    duel = active_duel
    duel.assign_attributes(state: "finished", result:, ended_at:, challenger_score: scores.first, opponent_score: scores.last,
      rules_version:, mode:)
    duel.assign_attributes(challenger_life: 3, opponent_life: 3, shooter: "challenger", ending: "life") if rules_version == 2
    duel.ending = ending || "points" if rules_version == LANES
    duel.save!
    { "challenger" => challenger, "opponent" => opponent }.each do |role, player|
      Game::DuelSeat.create!(duel:, role:, player_id: player&.id, status: "left")
    end
    duel
  end

  def lanes_duel(scores, **attributes)
    result = [ "draw", "challenger", "opponent" ][scores.first <=> scores.last]
    finished_duel(result:, scores:, rules_version: LANES, **attributes)
  end

  def detail(result) = result.to_h.values_at(:outcome, :opponent_id)

  test "wins, losses and draws are counted from the player's own seat, in one query" do
    finished_duel(result: "challenger")
    finished_duel(result: "opponent", scores: [ 4, 6 ])
    finished_duel(challenger: @hugo, opponent: @lea, result: "opponent", scores: [ 4, 6 ])
    finished_duel(challenger: @hugo, opponent: @lea, result: "challenger")
    finished_duel(challenger: @hugo, opponent: @lea, result: "challenger")
    finished_duel(result: "draw", scores: [ 5, 5 ])

    record = nil
    assert_queries_count(1) { record = Game::DuelRecord.call(@lea) }

    assert_equal Game::DuelRecord::Record.new(wins: 2, losses: 3, draws: 1), record
    assert_equal Game::DuelRecord::Record.new(wins: 3, losses: 2, draws: 1), Game::DuelRecord.call(@hugo)
  end

  test "a duel that did not finish counts for nobody, and a third player has no record" do
    finished_duel
    unfinished = active_duel
    unfinished.save!
    Game::DuelSeat.create!(duel: unfinished, role: "challenger", player_id: @lea.id, status: "seated")

    assert_equal Game::DuelRecord::Record.new(wins: 1, losses: 0, draws: 0), Game::DuelRecord.call(@lea)
    assert_equal Game::DuelRecord::NONE, Game::DuelRecord.call(@third)
    assert_queries_count(0) { assert_equal Game::DuelRecord::NONE, Game::DuelRecord.call(nil) }
  end

  test "an alpha duel counts in neither the record nor the head-to-head, a later rules version counts like the beta" do
    finished_duel
    finished_duel(result: "opponent", scores: [ 4, 6 ], rules_version: Game::DuelRules::VERSION)

    assert_equal Game::DuelRecord::Record.new(wins: 1, losses: 0, draws: 0), Game::DuelRecord.call(@lea)
    assert_equal Game::DuelRecord::Record.new(wins: 0, losses: 1, draws: 0), Game::DuelRecord.call(@hugo)
    assert_equal Game::DuelRecord::Record.new(wins: 1, losses: 0, draws: 0), Game::DuelRecord.against(@lea, [ @hugo ]).fetch(@hugo.id)
  end

  test "a shooting win and a lanes win count in the same record" do
    finished_duel
    lanes_duel([ 7, 4 ])

    assert_equal Game::DuelRecord::Record.new(wins: 2, losses: 0, draws: 0), Game::DuelRecord.call(@lea)
  end

  test "the feats read the widest gap and the one-point wins of the lanes duels won on points, in one query" do
    lanes_duel([ 9, 4 ])
    lanes_duel([ 6, 5 ])
    lanes_duel([ 3, 4 ], challenger: @hugo, opponent: @lea)
    lanes_duel([ 4, 3 ])
    lanes_duel([ 2, 12 ])
    lanes_duel([ 5, 5 ])

    feats = nil
    assert_queries_count(1) { feats = Game::DuelFeats.call(@lea) }

    assert_equal Game::DuelFeats::Feats.new(widest_margin: 5, one_point_wins: 3), feats
    assert_equal Game::DuelFeats::Feats.new(widest_margin: 10, one_point_wins: 0), Game::DuelFeats.call(@hugo)
  end

  test "the feats leave out shooting, alpha and practice duels and wins by absence" do
    finished_duel(scores: [ 20, 1 ])
    finished_duel(scores: [ 6, 4 ], rules_version: Game::DuelRules::VERSION)
    lanes_duel([ 20, 1 ], mode: "practice")
    lanes_duel([ 20, 19 ], mode: "practice")
    lanes_duel([ 20, 1 ], ending: "absence")
    lanes_duel([ 20, 19 ], ending: "absence")

    assert_equal Game::DuelFeats::NONE, Game::DuelFeats.call(@lea)
    assert_queries_count(0) { assert_equal Game::DuelFeats::NONE, Game::DuelFeats.call(nil) }
  end

  test "the head-to-head counts the duels against each opponent from the player's seat, in one query" do
    finished_duel
    finished_duel
    finished_duel(challenger: @hugo, opponent: @lea, result: "challenger")
    finished_duel(result: "draw", scores: [ 5, 5 ])
    finished_duel(challenger: @lea, opponent: @third, result: "opponent")

    banned = accounts_players(:banned)
    against = nil
    assert_queries_count(1) { against = Game::DuelRecord.against(@lea, [ @hugo, @third, banned ]) }

    assert_equal Game::DuelRecord::Record.new(wins: 2, losses: 1, draws: 1), against.fetch(@hugo.id)
    assert_equal Game::DuelRecord::Record.new(wins: 0, losses: 1, draws: 0), against.fetch(@third.id)
    assert_equal Game::DuelRecord::NONE, against.fetch(banned.id)
    assert_empty Game::DuelRecord.against(nil, [ @hugo ])
  end

  test "the last ten results, the newest first, each with the player's own outcome and the opponent" do
    12.times { |index| finished_duel(scores: [ 6, index % 5 ], ended_at: (20 - index).hours.ago) }
    lost = finished_duel(challenger: @hugo, opponent: @lea, result: "challenger", scores: [ 7, 3 ], ended_at: 1.minute.ago)
    drawn = finished_duel(result: "draw", scores: [ 5, 5 ], ended_at: 30.seconds.ago)

    results = Game::RecentDuels.call(@lea)

    assert_equal 10, results.size
    assert_equal [ drawn.token, lost.token ], results.first(2).map(&:token)
    assert_equal [ :draw, @hugo.id ], detail(results.first)
    assert_equal [ :loss, @hugo.id ], detail(results.second)
    assert_equal [ :win, @hugo.id ], detail(results.third)
    assert_equal 10, results.map(&:token).uniq.size
  end

  test "a result whose opponent left reads no opponent, and a player with no duel reads none" do
    finished_duel(opponent: nil)

    assert_nil Game::RecentDuels.call(@lea).first.opponent_id
    assert_empty Game::RecentDuels.call(@third)
    assert_empty Game::RecentDuels.call(nil)
  end
end
