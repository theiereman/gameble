require "test_helper"
require_relative "../../support/service_grades"
require_relative "../../support/singleton_stub"

class Game::GradeMembersJobTest < ActiveSupport::TestCase
  include ServiceGrades
  include SingletonStub

  setup do
    @member = accounts_players(:player)
    @idle = accounts_players(:moderator)
    claim_days(@member, 14)
    claim_days(@idle, 1)
    complete_sets(@member, 1)
  end

  def grades_of(player) = Game::ServiceGrade.where(player_id: player.id).pluck(:service, :grade).to_h

  def worn_of(player) = Game::PlayerState.where(player_id: player.id).pick(:worn_service)

  def store(player, grades, worn:)
    grades.each { |service, grade| Game::ServiceGrade.create!(player_id: player.id, service:, grade:) }
    Game::PlayerState.where(player_id: player.id).update_all(worn_service: worn)
  end

  test "a member at the median of a service with 14 days of service is graded 2 and wears it, announced once" do
    Game::GradeMembersJob.perform_now

    assert_equal({ "archives" => 2 }, grades_of(@member))
    assert_equal "archives", worn_of(@member)
    assert_empty grades_of(@idle)
    assert_nil worn_of(@idle)
    assert_equal [ { player_id: @member.id, grades: { "archives" => 2 } } ], game_events(@member, Game::MemberGraded).map(&:data)
    assert_equal 20, Game::ServiceThreshold.count
    assert_equal [ 1 ], Game::ServiceThreshold.distinct.pluck(:value)
  end

  test "a second run with no new activity changes no grade and announces nothing" do
    Game::GradeMembersJob.perform_now
    stamped = Game::ServiceGrade.pluck(:id, :updated_at)

    Game::GradeMembersJob.perform_now

    assert_equal stamped, Game::ServiceGrade.pluck(:id, :updated_at)
    assert_equal 1, game_events(@member, Game::MemberGraded).size
  end

  test "a member whose service's threshold rises past their figure keeps the grade, unannounced" do
    Game::GradeMembersJob.perform_now
    rival = accounts_players(:administrator)
    claim_days(rival, 1)
    [ @idle, rival ].each { complete_sets(it, 5) }

    Game::GradeMembersJob.perform_now

    assert_equal 5, Game::ServiceThreshold.find_by!(service: "archives", grade: 2).value
    assert_equal({ "archives" => 2 }, grades_of(@member))
    assert_equal 1, game_events(@member, Game::MemberGraded).size
  end

  test "a grade above what the thresholds now give is kept, unannounced" do
    store(@member, { "archives" => 3 }, worn: "archives")

    Game::GradeMembersJob.perform_now

    assert_equal({ "archives" => 3 }, grades_of(@member))
    assert_empty game_events(@member, Game::MemberGraded)
  end

  test "a tie keeps the worn service, a strictly higher grade replaces it" do
    store(@member, { "archives" => 3 }, worn: "archives")

    assert_equal({ "exchanges" => 3 }, Game::GradeMember.new.call(player: @member, grades: { "archives" => 2, "exchanges" => 3 }).value!)
    assert_equal "archives", worn_of(@member)

    Game::GradeMember.new.call(player: @member, grades: { "exchanges" => 4 }).value!
    assert_equal "exchanges", worn_of(@member)
    assert_equal({ "archives" => 3, "exchanges" => 4 }, grades_of(@member))
  end

  test "a member whose grading fails is reported and the others are still graded" do
    complete_sets(@idle, 1)
    claim_days(@idle, 13, last: 1.day.ago.utc.to_date)
    earned = Game::Services.method(:earned_grades)
    failing = ->(measure, thresholds) { measure.player_id == @idle.id ? raise("grading failed") : earned.call(measure, thresholds) }

    assert_error_reported(RuntimeError) do
      stub_singleton(Game::Services, :earned_grades, failing) { Game::GradeMembersJob.perform_now }
    end

    assert_equal({ "archives" => 2 }, grades_of(@member))
    assert_empty grades_of(@idle)
  end
end
