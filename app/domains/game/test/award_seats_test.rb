require "test_helper"
require_relative "support/service_grades"
require_relative "../../../../test/support/catalog_seeds"
require_relative "../../../../test/support/singleton_stub"
require_relative "../../../../test/support/rake_tasks"
require_relative "../../catalog/test/support/season_records"

class Game::AwardSeatsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include ServiceGrades
  include CatalogSeeds
  include SingletonStub
  include SeasonRecords
  include RakeTasks

  NOON = Time.utc(2026, 12, 9, 12)

  setup do
    travel_to NOON
    @a = accounts_players(:player)
    @b = accounts_players(:moderator)
    @c = accounts_players(:administrator)
    @first = catalog_seasons(:one)
    @first.update_columns(published_at: NOON - 1.week)
    @second = published_season!(number: 2, published_at: 1.hour.ago)
  end

  def award(season = @second) = Game::AwardSeats.new.call(season:)

  def candidate(player, service, grade: 3, active_on: Game::DailyBonusClaim.day_of(Time.current))
    claim_bonus_days(player, 1, last: active_on)
    Game::ServiceGrade.create!(player_id: player.id, service:, grade:)
  end

  def complete_sets_at(player, count, at: 1.day.ago)
    first = Game::SetTier.count + 900_000
    Game::SetTier.insert_all!(Array.new(count) { { player_id: player.id, set_id: first + it, tier: "complete", reached_by: "trade", reached_at: at } })
  end

  def seated(season_number) = Game::ServiceSeat.where(season_number:).pluck(:service, :player_id).to_h

  def hold(season_number, seats)
    Game::ServiceSeat.insert_all!(Game::Services::KEYS.map { { service: it, season_number:, player_id: seats[it]&.id } })
  end

  def nominations = Game::FeedEntry.where(kind: "nomination")

  def awarded_events = Rails.configuration.event_store.read.stream(Game::SeatsAwarded::STREAM).to_a

  test "the number one of each service among grade-3 members takes its seat, below grade 3 or outside the window counts for nothing" do
    candidate(@a, "archives")
    candidate(@b, "archives")
    candidate(@c, "archives", grade: 2)
    complete_sets_at(@a, 5)
    complete_sets_at(@b, 3)
    complete_sets_at(@b, 9, at: @first.published_at - 1.day)
    complete_sets_at(@c, 9)

    assert award.success?

    assert_equal({ "archives" => @a.id, "bourse" => nil, "exchanges" => nil, "exploration" => nil, "strategy" => nil }, seated(2))
    assert_equal [ { season_number: 2, seats: seated(2), dethroned: [] } ], awarded_events.map(&:data)
    assert_equal [ [ nil, 2 ] ], nominations.pluck(:player_id, :season_number)
    assert_empty Game::SeatNotice.all
  end

  test "events after the publication do not count" do
    candidate(@a, "archives")
    candidate(@b, "archives")
    complete_sets_at(@a, 1)
    complete_sets_at(@b, 5, at: 30.minutes.ago)

    award

    assert_equal @a.id, seated(2).fetch("archives")
  end

  test "a tie goes to the member whose last counted event came first" do
    candidate(@a, "archives")
    candidate(@b, "archives")
    complete_sets_at(@a, 4, at: 1.day.ago)
    complete_sets_at(@b, 4, at: 2.days.ago)

    award

    assert_equal @b.id, seated(2).fetch("archives")
  end

  test "a holder of the previous season left with no seat gets one notice; a new holder or one who keeps a seat gets none" do
    hold(1, { "exploration" => @a, "bourse" => @b, "strategy" => @c })
    candidate(@a, "exploration")
    candidate(@b, "exploration")
    Game::FirstDiscovery.where(card_season_id: catalog_card_seasons(:portal_one).id).update_all(player_id: @b.id, discovered_at: 1.day.ago)
    candidate(@c, "archives")
    complete_sets_at(@c, 1)

    award

    assert_equal({ "archives" => @c.id, "exploration" => @b.id }, seated(2).compact)
    assert_equal [ [ @a.id, 2 ] ], Game::SeatNotice.pluck(:player_id, :season_number)
    assert_equal [ @a.id ], awarded_events.sole.data.fetch(:dethroned)
    assert Game::ServiceGrade.exists?(player_id: @a.id, service: "exploration", grade: 3)
  end

  test "a second award for the same season is refused and writes nothing; the job ignores it" do
    candidate(@a, "archives")
    complete_sets_at(@a, 1)
    award

    assert_equal :already_awarded, award.failure
    Game::AwardSeatsJob.perform_now(@second.id)

    assert_equal 5, Game::ServiceSeat.count
    assert_equal 1, nominations.count
    assert_equal 1, awarded_events.size
  end

  test "the first award counts from the start and dethrones nobody" do
    candidate(@a, "archives", active_on: Game::DailyBonusClaim.day_of(@first.published_at))
    complete_sets_at(@a, 1, at: 3.years.ago)

    assert award(@first).success?

    assert_equal @a.id, seated(1).fetch("archives")
    assert_empty Game::SeatNotice.all
  end

  test "the job tries again after a deadlock and awards the season once it goes through" do
    candidate(@a, "archives")
    complete_sets_at(@a, 1)
    attempts = 0
    flaky = Game::AwardSeats.method(:new)
    failing_once = -> do
      attempts += 1
      attempts == 1 ? Class.new { def call(**) = raise(ActiveRecord::Deadlocked) }.new : flaky.call
    end

    stub_singleton(Game::AwardSeats, :new, failing_once) do
      Game::AwardSeatsJob.perform_now(@second.id)
      assert_enqueued_jobs 1, only: Game::AwardSeatsJob
      assert_empty Game::ServiceSeat.all
      perform_enqueued_jobs(only: Game::AwardSeatsJob)
    end

    assert_equal @a.id, seated(2).fetch("archives")
  end

  test "the job awards the season it is given" do
    candidate(@a, "archives")
    complete_sets_at(@a, 1)

    Game::AwardSeatsJob.perform_now(@second.id)

    assert_equal @a.id, seated(2).fetch("archives")
  end

  test "publishing a season enqueues the award once the publication commits, and the award seats the season's number one once" do
    @second.destroy!
    candidate(@a, "archives")
    complete_sets_at(@a, 1)
    season = seed_card_seasons(distinct_scores(150))

    assert_enqueued_with(job: Game::AwardSeatsJob, args: [ season.id ]) do
      Catalog::PublishSeason.new.call(number: season.number, name_en: "Spring", name_fr: "Printemps").value!
    end
    perform_enqueued_jobs(only: Game::AwardSeatsJob)

    assert_equal @a.id, seated(season.number).fetch("archives")
    assert_equal [ season.number ], nominations.pluck(:season_number)
  end

  def run_first_run_task = capture_io { rake_task("game:award_seats_first_run").execute }.first

  test "the first run seats the Committee of the season under way from its race so far, once" do
    candidate(@a, "archives")
    complete_sets_at(@a, 2, at: 30.minutes.ago)
    complete_sets_at(@b, 9, at: 30.minutes.ago)

    assert_match(/season 2 Committee seated in archives/, run_first_run_task)
    assert_equal({ "archives" => @a.id, "bourse" => nil, "exchanges" => nil, "exploration" => nil, "strategy" => nil }, seated(2))
    assert_equal 1, nominations.count

    assert_match(/already seated/, run_first_run_task)
    assert_equal 1, nominations.count
  end

  test "the first run seats nobody while no grade-3 member leads a race" do
    candidate(@a, "archives", grade: 2)
    complete_sets_at(@a, 2, at: 30.minutes.ago)

    assert_match(/nobody leads a race yet/, run_first_run_task)
    assert_empty Game::ServiceSeat.all
  end

  def grade_in(player, service) = Game::ServiceGrade.create!(player_id: player.id, service:, grade: 3)

  def discover(player, *fixtures, at: 1.day.ago)
    Game::FirstDiscovery.where(card_season_id: fixtures.map { catalog_card_seasons(it).id }).update_all(player_id: player.id, discovered_at: at)
  end

  def stand(player, service, percentile)
    Game::ServiceStanding.upsert({ player_id: player.id, service:, figure: 1, percentile: }, unique_by: [ :player_id, :service ])
  end

  def two_races(at: 1.day.ago)
    candidate(@a, "archives")
    grade_in(@a, "exploration")
    candidate(@b, "archives")
    candidate(@c, "exploration")
    complete_sets_at(@a, 5, at:)
    complete_sets_at(@b, 2, at:)
    discover(@a, :portal_one, :rare_card_one, at:)
    discover(@c, :common_card_one, at:)
  end

  test "a member leading two races takes the one where their rank is best, and the seat they leave goes to its runner-up" do
    two_races
    stand(@a, "archives", 90)
    stand(@a, "exploration", 97)

    award

    assert_equal({ "archives" => @b.id, "exploration" => @a.id }, seated(2).compact)
  end

  test "the best rank is the higher stored percentile, wherever the member leads" do
    two_races
    stand(@a, "archives", 97)
    stand(@a, "exploration", 90)

    award

    assert_equal({ "archives" => @a.id, "exploration" => @c.id }, seated(2).compact)
  end

  test "a service whose only candidate holds another seat stays vacant" do
    candidate(@a, "archives")
    grade_in(@a, "exploration")
    complete_sets_at(@a, 3)
    discover(@a, :portal_one)
    stand(@a, "archives", 60)
    stand(@a, "exploration", 90)

    award

    assert_equal({ "exploration" => @a.id }, seated(2).compact)
  end

  test "a holder who moves to another seat gets no dethroned notice" do
    hold(1, { "exploration" => @a, "bourse" => @b })
    two_races
    stand(@a, "archives", 97)
    stand(@a, "exploration", 90)

    award

    assert_equal({ "archives" => @a.id, "exploration" => @c.id }, seated(2).compact)
    assert_equal [ @b.id ], awarded_events.sole.data.fetch(:dethroned)
    assert_equal [ [ @b.id, 2 ] ], Game::SeatNotice.pluck(:player_id, :season_number)
  end

  test "the first run seats one seat per member" do
    two_races(at: 30.minutes.ago)
    stand(@a, "archives", 97)
    stand(@a, "exploration", 90)

    run_first_run_task

    assert_equal({ "archives" => @a.id, "exploration" => @c.id }, seated(2).compact)
  end
end
