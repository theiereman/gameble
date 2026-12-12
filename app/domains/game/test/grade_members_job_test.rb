require "test_helper"
require_relative "support/service_grades"
require_relative "../../../../test/support/singleton_stub"
require_relative "../../../../test/support/rake_tasks"
require_relative "../../accounts/test/support/player_records"

class Game::GradeMembersJobTest < ActiveSupport::TestCase
  include ServiceGrades
  include SingletonStub
  include RakeTasks
  include PlayerRecords

  setup do
    @member = accounts_players(:player)
    @idle = accounts_players(:moderator)
    claim_bonus_days(@member, 14)
    claim_bonus_days(@idle, 1)
    complete_sets(@member, 1)
  end

  def grades_of(player) = Game::ServiceGrade.where(player_id: player.id).pluck(:service, :grade).to_h

  def worn_of(player) = Game::PlayerState.where(player_id: player.id).pick(:worn_service)

  def store(player, grades, worn:)
    grades.each { |service, grade| Game::ServiceGrade.create!(player_id: player.id, service:, grade:) }
    Game::PlayerState.where(player_id: player.id).update_all(worn_service: worn)
  end

  def reorganisations = Game::FeedEntry.where(kind: "reorganisation")

  def fill_cohort(size)
    (size - Game::DailyBonusClaim.distinct.count(:player_id)).times do |number|
      claim_bonus_days(create_player(steam_id: (76561197960800000 + number).to_s), 1)
    end
  end

  def announced_promotions = Game::FeedEntry.where(kind: "promotion").count + Game::PromotionNotice.count

  test "a member at the median of a service with 14 days of service is graded 2 and wears it, announced once" do
    grade_members

    assert_equal({ "archives" => 2 }, grades_of(@member))
    assert_equal "archives", worn_of(@member)
    assert_empty grades_of(@idle)
    assert_nil worn_of(@idle)
    assert_equal [ { player_id: @member.id, grades: { "archives" => 2 }, retroactive: true } ], game_events(@member, Game::MemberGraded).map(&:data)
    assert_equal 20, Game::ServiceThreshold.count
    assert_equal [ 1 ], Game::ServiceThreshold.distinct.pluck(:value)
  end

  def standings = Game::ServiceStanding.order(:player_id, :service).pluck(:player_id, :service, :figure, :percentile)

  test "each active member's standing in every service is written, then replaced on the next run" do
    grade_members

    assert_equal Game::Services::KEYS.flat_map { |service| [ [ @member.id, service ], [ @idle.id, service ] ] }.sort, standings.map { it.first(2) }.sort
    assert_equal [ [ 1, 50 ], [ 0, 0 ] ], [ @member, @idle ].map { |player| Game::ServiceStanding.where(player_id: player.id, service: "archives").pick(:figure, :percentile) }

    complete_sets(@idle, 2)
    grade_members

    assert_equal [ [ 1, 0 ], [ 2, 50 ] ], [ @member, @idle ].map { |player| Game::ServiceStanding.where(player_id: player.id, service: "archives").pick(:figure, :percentile) }
    assert_equal 10, Game::ServiceStanding.count
  end

  test "a member who is no longer active loses their standings on the next run" do
    grade_members
    Game::DailyBonusClaim.where(player_id: @idle.id).delete_all

    grade_members

    assert_equal [ @member.id ], Game::ServiceStanding.distinct.pluck(:player_id)
  end

  test "a second run with no new activity changes no grade and announces nothing" do
    grade_members
    stamped = Game::ServiceGrade.pluck(:id, :updated_at)

    grade_members

    assert_equal stamped, Game::ServiceGrade.pluck(:id, :updated_at)
    assert_equal 1, game_events(@member, Game::MemberGraded).size
  end

  test "a member whose service's threshold rises past their figure keeps the grade, unannounced" do
    grade_members
    rival = accounts_players(:administrator)
    claim_bonus_days(rival, 1)
    [ @idle, rival ].each { complete_sets(it, 5) }

    grade_members

    assert_equal 5, Game::ServiceThreshold.find_by!(service: "archives", grade: 2).value
    assert_equal({ "archives" => 2 }, grades_of(@member))
    assert_equal 1, game_events(@member, Game::MemberGraded).size
  end

  test "a grade above what the thresholds now give is kept, unannounced" do
    store(@member, { "archives" => 3 }, worn: "archives")

    grade_members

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

  test "a member whose grading fails is reported, the others are still graded, and the first run stays silent for them the next night" do
    complete_sets(@idle, 1)
    claim_bonus_days(@idle, 13, last: 1.day.ago.utc.to_date)
    earned = Game::Services.method(:earned_grades)
    failing = ->(measure, thresholds) { measure.player_id == @idle.id ? raise("grading failed") : earned.call(measure, thresholds) }

    assert_error_reported(RuntimeError) do
      stub_singleton(Game::Services, :earned_grades, failing) { grade_members }
    end

    assert_equal({ "archives" => 2 }, grades_of(@member))
    assert_empty grades_of(@idle)
    assert_empty reorganisations

    grade_members

    assert_equal({ "archives" => 2 }, grades_of(@idle))
    assert_equal [ true ], game_events(@idle, Game::MemberGraded).map { it.data[:retroactive] }
    assert_equal 0, announced_promotions
    assert_equal 1, reorganisations.count
  end

  test "the first run grades every member retroactively, announces no promotion and posts the one reorganisation" do
    claim_bonus_days(@idle, 89, last: 1.day.ago.utc.to_date)
    complete_sets(@idle, 3)

    grade_members

    assert_equal({ "archives" => 4 }, grades_of(@idle))
    assert_equal({ "archives" => 2 }, grades_of(@member))
    assert_equal 0, announced_promotions
    assert_equal 1, reorganisations.count
    assert_nil reorganisations.sole.player_id
  end

  test "after the reorganisation a member's very first grading is silent whatever the day, in the feed and in the bell" do
    grade_members
    claim_bonus_days(@idle, 89, last: 1.day.ago.utc.to_date)
    complete_sets(@idle, 3)

    grade_members

    assert_equal({ "archives" => 4 }, grades_of(@idle))
    assert_equal [ true ], game_events(@idle, Game::MemberGraded).map { it.data[:retroactive] }
    assert_equal 0, announced_promotions
    assert_equal 1, reorganisations.count
  end

  test "after the reorganisation a promotion of an already graded member is announced, and no second reorganisation is posted" do
    grade_members
    claim_bonus_days(@member, 16, last: 14.days.ago.utc.to_date)

    grade_members

    assert_equal({ "archives" => 3 }, grades_of(@member))
    assert_equal [ { player_id: @member.id, grades: { "archives" => 3 } } ], game_events(@member, Game::MemberGraded).reject { it.data[:retroactive] }.map(&:data)
    assert_equal [ [ @member.id, 3 ] ], Game::FeedEntry.where(kind: "promotion").pluck(:player_id, :grade)
    assert_equal 1, reorganisations.count
  end

  test "with no member to grade nothing is announced" do
    Game::DailyBonusClaim.delete_all

    grade_members

    assert_empty Game::ServiceGrade.all
    assert_empty reorganisations
  end

  test "when active members earn no grade at all nothing is announced" do
    Game::DailyBonusClaim.where(player_id: @member.id).delete_all
    Game::SetTier.delete_all

    grade_members

    assert_empty Game::ServiceGrade.all
    assert_empty reorganisations
  end

  test "under the minimum cohort nobody is graded and the thresholds and standings are left as they were" do
    grade_members
    complete_sets(@idle, 5)
    thresholds = Game::ServiceThreshold.order(:service, :grade).pluck(:service, :grade, :value, :computed_on)
    kept = standings
    fill_cohort(Game::Services::MINIMUM_COHORT - 1)

    assert_no_error_reported { assert_equal :below_cohort, Game::GradeMembersJob.perform_now }

    assert_equal thresholds, Game::ServiceThreshold.order(:service, :grade).pluck(:service, :grade, :value, :computed_on)
    assert_equal kept, standings
    assert_equal({ "archives" => 2 }, grades_of(@member))
    assert_equal 1, reorganisations.count
  end

  test "at the minimum cohort the job grades the members" do
    fill_cohort(Game::Services::MINIMUM_COHORT)

    assert_equal :graded, Game::GradeMembersJob.perform_now

    assert_equal({ "archives" => 2 }, grades_of(@member))
    assert_equal 1, reorganisations.count
  end

  test "a first run that fails before grading everyone posts no reorganisation, so the next run is still retroactive" do
    stub_singleton(Game::Services, :thresholds, ->(*) { raise "thresholds failed" }) do
      assert_raises(RuntimeError) { grade_members }
    end
    assert_empty reorganisations

    grade_members

    assert_equal [ true ], game_events(@member, Game::MemberGraded).map { it.data[:retroactive] }
    assert_equal 0, announced_promotions
    assert_equal 1, reorganisations.count
  end

  test "a member at the top of a service with 180 days stays at 4 until its top feat, then reaches 5 the next night, in the feed" do
    claim_bonus_days(@member, 166, last: 14.days.ago.utc.to_date)

    grade_members

    assert_equal({ "archives" => 4 }, grades_of(@member))

    Game::AchievementUnlock.create!(player_id: @member.id, achievement: "boosters_5000", unlocked_at: Time.current)
    grade_members

    assert_equal({ "archives" => 5 }, grades_of(@member))
    assert_equal [ { player_id: @member.id, grades: { "archives" => 5 } } ], game_events(@member, Game::MemberGraded).reject { it.data[:retroactive] }.map(&:data)
    assert_equal [ [ @member.id, 5 ] ], Game::FeedEntry.where(kind: "promotion").pluck(:player_id, :grade)
  end

  test "the reorganisation is announced once" do
    Game::AnnounceReorganisation.new.call.value!

    assert_equal :already_announced, Game::AnnounceReorganisation.new.call.failure
    assert_equal 1, reorganisations.count
  end

  def run_first_run_task = capture_io { rake_task("game:grade_members_first_run").execute }.first

  test "the first deploy's task grades the members and announces the reorganisation once; a second run changes nothing" do
    fill_cohort(Game::Services::MINIMUM_COHORT)
    out = run_first_run_task
    again = run_first_run_task

    assert_equal({ "archives" => 2 }, grades_of(@member))
    assert_equal 1, game_events(@member, Game::MemberGraded).size
    assert_equal 1, reorganisations.count
    assert_match(/1 member\(s\) hold a grade, the reorganisation announced/, out)
    assert_match(/already announced/, again)
  end

  test "the first deploy's task under the minimum cohort is a quiet success that grades nobody" do
    out = run_first_run_task

    assert_match(/fewer than #{Game::Services::MINIMUM_COHORT} active members/, out)
    assert_empty Game::ServiceGrade.all
    assert_empty reorganisations
  end

  test "the first deploy's task aborts when grading did not complete for every member, and a rerun finishes it" do
    fill_cohort(Game::Services::MINIMUM_COHORT)
    earned = Game::Services.method(:earned_grades)
    failing = ->(measure, thresholds) { measure.player_id == @idle.id ? raise("grading failed") : earned.call(measure, thresholds) }

    error = assert_raises(SystemExit) do
      assert_error_reported(RuntimeError) { stub_singleton(Game::Services, :earned_grades, failing) { capture_io { rake_task("game:grade_members_first_run").execute } } }
    end

    assert_not error.success?
    assert_empty reorganisations
    assert_match(/announced/, run_first_run_task)
    assert_equal 1, reorganisations.count
  end
end
