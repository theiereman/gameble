require "test_helper"

class Game::SeatAssignmentTest < ActiveSupport::TestCase
  def race(**standings)
    Game::Services::KEYS.index_with do |service|
      standings.fetch(service.to_sym, []).map { |player_id, figure| Game::SeatRace::Standing.new(player_id:, figure:, last_counted_at: nil) }
    end
  end

  def percentiles(**by_service) = by_service.flat_map { |service, ranks| ranks.map { |player_id, percentile| [ [ player_id, service.to_s ], percentile ] } }.to_h

  def seats(race, percentiles) = Game::SeatAssignment.seats(Game::SeatAssignment.call(race, percentiles:)).compact

  test "a member who leads no second race keeps every seat as it is" do
    standings = race(archives: [ [ 1, 5 ], [ 2, 3 ] ], bourse: [ [ 3, 4 ] ])

    assert_equal({ "archives" => 1, "bourse" => 3 }, seats(standings, {}))
  end

  test "a chain of three settles in one run" do
    standings = race(archives: [ [ 1, 9 ], [ 3, 2 ] ], bourse: [ [ 1, 9 ], [ 2, 4 ] ], exchanges: [ [ 2, 7 ], [ 3, 1 ] ])
    ranks = percentiles(archives: { 1 => 99, 3 => 50 }, bourse: { 1 => 90, 2 => 70 }, exchanges: { 2 => 60, 3 => 40 })

    assert_equal({ "archives" => 1, "bourse" => 2, "exchanges" => 3 }, seats(standings, ranks))
  end

  test "a tie on the rank goes to the service with the larger lead over the runner-up" do
    standings = race(archives: [ [ 1, 10 ], [ 2, 9 ] ], bourse: [ [ 1, 10 ], [ 3, 4 ] ])
    ranks = percentiles(archives: { 1 => 90 }, bourse: { 1 => 90 })

    assert_equal({ "archives" => 2, "bourse" => 1 }, seats(standings, ranks))
  end

  test "a tie on the rank and the lead goes to the first service in the order of the services" do
    standings = race(archives: [ [ 1, 10 ], [ 2, 5 ] ], bourse: [ [ 1, 10 ], [ 3, 5 ] ])
    ranks = percentiles(archives: { 1 => 90 }, bourse: { 1 => 90 })

    assert_equal({ "archives" => 1, "bourse" => 3 }, seats(standings, ranks))
  end

  test "the ordering puts the holder first, then the others behind, leaving out members seated elsewhere" do
    standings = race(archives: [ [ 1, 9 ], [ 2, 5 ], [ 3, 2 ] ], bourse: [ [ 1, 8 ] ])
    ranks = percentiles(archives: { 1 => 80 }, bourse: { 1 => 95 })

    assignment = Game::SeatAssignment.call(standings, percentiles: ranks)

    assert_equal [ 2, 3 ], assignment.fetch("archives").map(&:player_id)
    assert_equal [ 1 ], assignment.fetch("bourse").map(&:player_id)
  end
end
