require "test_helper"
require "support/game_packs"
require "support/squad_fixtures"

class Game::Squads::WeeklyWarsTest < ActiveSupport::TestCase
  include GamePacks
  include SquadFixtures

  setup do
    @monday = Time.current.utc.beginning_of_week
    travel_to @monday + 10.minutes
  end

  def squad_of(size, name)
    members = Array.new(size) { squad_player(0, 0) }
    claim_daily_bonus(members, inactive: nil)
    found_squad(name, members, "public")
  end

  def run_job(now: Time.current) = Game::Squads::WeeklyWarsJob.perform_now(now:)

  def paired_squads = Game::SquadWarSide.where(starts_at: @monday).pluck(:squad_id)

  test "eight eligible squads are paired and the odd one sits out" do
    squads = Array.new(9) { |index| squad_of(2, "Escouade #{index}") }

    run_job

    assert_equal 4, Game::SquadWar.where(starts_at: @monday).count
    assert_equal 8, paired_squads.uniq.size
    odd = Game::SquadSitOut.find_by!(starts_at: @monday)
    assert_equal "odd", odd.reason
    assert_equal squads.map(&:id).sort, (paired_squads + [ odd.squad_id ]).sort
    assert Game::SquadWar.all.all? { it.ends_at == it.starts_at + 7.days && it.status == "running" }
  end

  test "a rerun changes nothing" do
    Array.new(5) { |index| squad_of(2, "Escouade #{index}") }
    run_job
    before = [ Game::SquadWar.pluck(:id), Game::SquadWarSide.pluck(:id, :squad_id), Game::SquadWarMember.pluck(:id), Game::SquadSitOut.pluck(:id) ]

    assert_no_difference -> { Rails.configuration.event_store.read.count } do
      run_job(now: Time.current + 3.hours)
    end

    assert_equal before, [ Game::SquadWar.pluck(:id), Game::SquadWarSide.pluck(:id, :squad_id), Game::SquadWarMember.pluck(:id), Game::SquadSitOut.pluck(:id) ]
  end

  test "the roster is frozen at pairing and a later joiner is left out" do
    squad = squad_of(2, "Escouade A")
    other = squad_of(2, "Escouade B")
    late = squad_player(0, 0)
    Game::SquadMember.create!(squad:, player_id: late.id, joined_at: Time.current + 1.minute)
    run_job
    squad.members.where(player_id: squad.members.first.player_id).delete_all

    roster = Game::SquadWarMember.where(side_id: Game::SquadWarSide.where(squad_id: [ squad.id, other.id ]).select(:id)).pluck(:player_id)

    assert_equal 4, roster.size
    assert_not_includes roster, late.id
  end

  test "a run past the pairing window pairs nothing" do
    2.times { |index| squad_of(2, "Escouade #{index}") }

    run_job(now: @monday + 25.hours)

    assert_equal 0, Game::SquadWar.count
    assert_equal 0, Game::SquadWarRound.count
  end

  test "a squad of two members with one inactive is ineligible and is told why" do
    active = squad_of(2, "Escouade A")
    other = squad_of(2, "Escouade B")
    tired = squad_of(2, "Escouade C")
    Game::DailyBonusClaim.where(player_id: tired.members.first.player_id).delete_all

    run_job

    assert_equal [ active.id, other.id ].sort, paired_squads.sort
    assert_equal "ineligible", Game::SquadSitOut.find_by!(squad_id: tired.id).reason
    assert_equal :ineligible, Game::Squads::CurrentWar.sat_out_reason(tired)
  end

  test "last week's opponent is avoided when another squad is free" do
    a, b = Array.new(4) { |index| squad_of(2, "Escouade #{index}") }
    Game::Squads::StartRound.new.call(starts_at: @monday - 7.days).value!
    Game::Squads::PairWar.new.call(squad_a: a, squad_b: b, starts_at: @monday - 7.days).value!

    run_job

    sides = Game::SquadWarSide.where(starts_at: @monday)
    war_of_a = sides.find_by!(squad_id: a.id).war_id
    assert_not_equal war_of_a, sides.find_by!(squad_id: b.id).war_id
  end

  test "the pairing is the same on every run for a week" do
    Array.new(6) { |index| squad_of(2, "Escouade #{index}") }
    first = Game::Squads::StartRound.new.call(starts_at: @monday).value!.map { |pair| pair.map(&:id) }
    Game::SquadWarRound.delete_all

    assert_equal first, Game::Squads::StartRound.new.call(starts_at: @monday).value!.map { |pair| pair.map(&:id) }
  end

  test "one failing pair does not block the others and the next run retries it" do
    Array.new(4) { |index| squad_of(2, "Escouade #{index}") }
    failing = Object.new
    calls = 0
    real = Game::Squads::PairWar.new
    failing.define_singleton_method(:call) do |**args|
      calls += 1
      raise "boom" if calls == 1

      real.call(**args)
    end

    original = Game::Squads::PairWar.method(:new)
    Game::Squads::PairWar.define_singleton_method(:new) { |*| failing }
    begin
      run_job
    ensure
      Game::Squads::PairWar.define_singleton_method(:new, original)
    end

    assert_equal 1, Game::SquadWar.count
    run_job(now: Time.current + 1.hour)
    assert_equal 2, Game::SquadWar.count
  end

  test "a pair is refused when a squad already has a war that week or is dissolved" do
    a, b, c = Array.new(3) { |index| squad_of(2, "Escouade #{index}") }
    [ @monday, @monday + 7.days ].each { Game::SquadWarRound.create!(starts_at: it, created_at: Time.current) }
    Game::Squads::PairWar.new.call(squad_a: a, squad_b: b, starts_at: @monday).value!

    assert_equal :already_paired, Game::Squads::PairWar.new.call(squad_a: a, squad_b: c, starts_at: @monday).failure
    c.update!(dissolved_at: Time.current)
    assert_equal :squad_dissolved, Game::Squads::PairWar.new.call(squad_a: b, squad_b: c, starts_at: @monday + 7.days).failure
  end

  test "each rostered player hears of the war in the bell and the squad page names the opponent" do
    a = squad_of(2, "Escouade A")
    b = squad_of(2, "Escouade B")
    run_job
    member = Accounts::PlayerDirectory.call.find(a.members.first.player_id)

    lines = Game::BellItems.call(member).squads

    assert_equal [ :war_started ], lines.map(&:kind)
    assert_equal b.name, lines.first.squad_name
    assert_equal a.token, lines.first.squad_token
    current = Game::Squads::CurrentWar.for(a)
    assert_equal b.id, current.opponent.id
    assert_not current.settling?
    assert Game::Squads::CurrentWar.for(a, now: @monday + 8.days).settling?
  end

  test "active members are the bonus claimants of the thirty days, exact at the edge, without banned or bot accounts" do
    inside, outside, banned = Array.new(3) { squad_player(0, 0) }
    today = Time.current.utc.to_date
    [ [ inside, today - 29 ], [ outside, today - 30 ], [ banned, today ] ].each do |player, day|
      pack = Game::Pack.create!(**Game::Pack.row(player_id: player.id, kind: :bonus, season_id: Catalog::PublishedSeason.call.id, card_season_ids: [ catalog_card_seasons(:common_card_one).id ] * 3, available_at: day.beginning_of_day))
      Game::DailyBonusClaim.create!(player_id: player.id, day:, pack_id: pack.id)
    end
    banned.update!(banned_at: Time.current)

    active = Game::ActiveMembers.as_of(Time.current).pluck(:player_id)

    assert_includes active, inside.id
    assert_not_includes active, outside.id
    assert_not_includes active, banned.id
  end

  test "a pair that fails to open is reported and its surviving squad sits out as odd, an already paired one is not reported" do
    squad_of(2, "Escouade A")
    squad_of(2, "Escouade B")
    reported = []
    subscriber = Object.new
    subscriber.define_singleton_method(:report) { |error, **| reported << error.message }
    Rails.error.subscribe(subscriber)
    failing = Object.new
    failing.define_singleton_method(:call) { |squad_a:, squad_b:, starts_at:| squad_b.update!(dissolved_at: Time.current).then { Dry::Monads::Failure(:squad_dissolved) } }
    original = Game::Squads::PairWar.method(:new)
    Game::Squads::PairWar.define_singleton_method(:new) { |*| failing }
    begin
      run_job
    ensure
      Game::Squads::PairWar.define_singleton_method(:new, original)
      Rails.error.unsubscribe(subscriber)
    end

    assert_equal [ "war pairing refused: squad_dissolved" ], reported
    assert_equal "odd", Game::SquadSitOut.find_by!(starts_at: @monday).reason
    assert_equal Game::Squad.live.sole.id, Game::SquadSitOut.find_by!(starts_at: @monday).squad_id
    assert_equal 0, Game::SquadWar.count
  end

  test "an inactive member is left off the roster that the eligibility count ignored" do
    squad = squad_of(3, "Escouade A")
    squad_of(2, "Escouade B")
    tired = squad.members.order(:id).last.player_id
    Game::DailyBonusClaim.where(player_id: tired).delete_all

    run_job

    roster = Game::SquadWarMember.where(side_id: Game::SquadWarSide.where(squad_id: squad.id).select(:id)).pluck(:player_id)
    assert_equal 2, roster.size
    assert_not_includes roster, tired
  end

  test "a run that cannot take the week's lock does nothing, and the next one does" do
    2.times { |index| squad_of(2, "Escouade #{index}") }
    key = @monday.to_i / 1.week.to_i
    config = ApplicationRecord.connection_db_config.configuration_hash
    other = PG.connect(host: config[:host], port: config[:port], dbname: config[:database], user: config[:username], password: config[:password])
    begin
      assert_equal "t", other.exec_params("SELECT pg_try_advisory_lock($1, $2)", [ Game::Squads::WeeklyWarsJob::LOCK_NAMESPACE, key ]).getvalue(0, 0)

      run_job
      assert_equal 0, Game::SquadWar.count
    ensure
      other.exec("SELECT pg_advisory_unlock_all()")
      other.close
    end

    ApplicationRecord.connection_pool.clear_query_cache
    run_job
    assert_equal 1, Game::SquadWar.count
  end
end
