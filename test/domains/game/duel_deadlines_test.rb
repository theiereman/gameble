require "test_helper"
require_relative "../../support/live_duels"

# A version-2 challenge nobody answered lapses at its deadline; a version-1 duel and a duel under way are left as they are.
class Game::DuelDeadlinesTest < ActiveSupport::TestCase
  include LiveDuels

  setup do
    travel_to Time.zone.now.change(usec: 0)
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    complete_deck(@lea, "Lea")
    complete_deck(@hugo, "Hugo")
  end

  def challenge
    duel = Game::Duel.create!(state: "challenged", rules_version: 2, move_number: 0, move_deadline_at: 60.seconds.from_now)
    Game::DuelSeat.create!(duel:, role: "challenger", player_id: @lea.id, status: "seated")
    Game::DuelSeat.create!(duel:, role: "opponent", player_id: @hugo.id, status: "invited")
    duel
  end

  def events(type) = Rails.configuration.event_store.read.of_type([ type ]).count

  test "a challenge not accepted in time lapses for both: the seats leave and the event is written once" do
    duel = challenge
    travel 63.seconds

    Game::DuelDeadlineJob.perform_now(duel.token, 0)

    duel.reload
    assert_equal [ "lapsed", 1 ], [ duel.state, duel.move_number ]
    assert_equal [ "left", "left" ], Game::DuelSeat.where(duel_id: duel.id).order(:id).pluck(:status)
    assert_equal 1, events(Game::DuelChallengeLapsed)
    Game::DuelDeadlineJob.perform_now(duel.token, 0)
    Game::SweepDuelDeadlinesJob.perform_now
    assert_equal 1, events(Game::DuelChallengeLapsed)
  end

  test "the sweep catches a challenge whose job was lost" do
    challenged = challenge
    travel 61.seconds
    assert_includes Game::DuelsDue.call(Time.current), challenged.token

    Game::SweepDuelDeadlinesJob.perform_now

    assert_equal "lapsed", challenged.reload.state
  end

  test "the sweep leaves an active duel as it is" do
    active = start_duel(@lea, @hugo)
    travel 61.seconds

    Game::SweepDuelDeadlinesJob.perform_now

    assert_equal [ "active", 0, 0 ], [ active.reload.state, active.move_number, active.rounds.count ]
  end

  test "the job and the sweep leave an overdue version-1 challenge as it is" do
    duel = challenge
    duel.update_columns(rules_version: Game::DuelRules::VERSION)
    travel 63.seconds

    Game::DuelDeadlineJob.perform_now(duel.token, 0)
    Game::SweepDuelDeadlinesJob.perform_now

    assert_empty Game::DuelsDue.call(Time.current)
    assert_equal [ "challenged", 0 ], [ duel.reload.state, duel.move_number ]
  end
end
