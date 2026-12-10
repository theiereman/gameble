require "test_helper"
require_relative "../../support/lock_races"
require_relative "../../../app/domains/accounts/test/support/player_lookups"
require_relative "../../../app/domains/accounts/test/support/moderation_records"
require_relative "../../../app/domains/accounts/test/support/moderation_cleanup"

# The rank rule and the reports under the player's lock: a promotion that
# commits while a ban or a dismissal waits makes it refuse, as does a
# demotion of the member of staff while a ban waits on their row, and a
# dismissal that waits on a ban finds the reports handled. Each thread has
# its own connection, so the test commits for real; it uses players of its
# own and removes them afterwards.
class Accounts::ModerationRankConcurrencyTest < ActiveSupport::TestCase
  include LockRaces
  include PlayerLookups
  include ModerationRecords
  include ModerationCleanup

  self.use_transactional_tests = false

  setup do
    @moderator = accounts_players(:moderator)
    @target = create_player(steam_id: "76561197960390301")
    @reporter = create_player(steam_id: "76561197960390302")
    @report = report(@target, reporter: @reporter)
  end

  teardown do
    ids = [ @target.id, @reporter.id, @staff&.id ].compact
    purge_reports(ids)
    connection = ActiveRecord::Base.connection
    streams = ids.flat_map { |id| [ Game::Operation.stream_name(id), "Accounts::Player$#{id}" ] }
    event_ids = connection.select_values(ActiveRecord::Base.sanitize_sql_array([ "SELECT event_id FROM event_store_events_in_streams WHERE stream IN (?)", streams ]))
    connection.exec_delete(ActiveRecord::Base.sanitize_sql_array([ "DELETE FROM event_store_events_in_streams WHERE event_id IN (?)", event_ids ])) if event_ids.any?
    connection.exec_delete(ActiveRecord::Base.sanitize_sql_array([ "DELETE FROM event_store_events WHERE event_id IN (?)", event_ids ])) if event_ids.any?
    purge_moderation_actions(ids)
    delete_players(ids)
  end

  def events(type) = Rails.configuration.event_store.read.stream("Accounts::Player$#{@target.id}").of_type(type).to_a

  # The target as a request read it, before the race.
  def stale_target = fresh_player(@target.id)

  def promote = -> { fresh_player(@target.id).update!(role: :moderator) }

  test "a promotion that commits while a ban waits on the row refuses the ban" do
    stale = stale_target

    _, banning = first_holding_the_lock(promote, -> { Accounts::BanPlayer.new.call(staff: @moderator, player: stale, reason: "Rude name") })

    assert_equal Dry::Monads::Failure(:outranked), banning
    assert_not @target.reload.banned?
    assert_nil @report.reload.handled_at
    assert_empty events(Accounts::PlayerBanned)
  end

  test "a demotion of the member of staff that commits while a ban waits on their row refuses the ban" do
    @staff = create_player(steam_id: "76561197960390303", role: :moderator)
    stale_staff = fresh_player(@staff.id)
    demote = -> { Accounts::SetRole.new.call(steam_id: @staff.steam_id, role: "player").value! }

    _, banning = first_holding_the_lock(demote, -> { Accounts::BanPlayer.new.call(staff: stale_staff, player: stale_target, reason: "Rude name") })

    assert_equal Dry::Monads::Failure(:staff_required), banning
    assert_not @target.reload.banned?
    assert_nil @report.reload.handled_at
    assert_empty events(Accounts::PlayerBanned)
  end

  test "a promotion that commits while a dismissal waits on the row refuses the dismissal" do
    stale = stale_target

    _, dismissal = first_holding_the_lock(promote, -> { Accounts::DismissReports.new.call(staff: @moderator, player: stale) })

    assert_equal Dry::Monads::Failure(:outranked), dismissal
    assert_nil @report.reload.handled_at
    assert_empty events(Accounts::ReportsDismissed)
  end

  test "a dismissal that waits on a ban finds the reports handled" do
    stale = stale_target
    ban = -> { Accounts::BanPlayer.new.call(staff: @moderator, player: fresh_player(@target.id), reason: "Rude name") }

    banning, dismissal = first_holding_the_lock(ban, -> { Accounts::DismissReports.new.call(staff: @moderator, player: stale) })

    assert banning.success?
    assert_equal Dry::Monads::Failure(:no_open_reports), dismissal
    assert_predicate @target.reload, :banned?
    assert_not_nil @report.reload.handled_at
    assert_equal 1, events(Accounts::PlayerBanned).size
    assert_empty events(Accounts::ReportsDismissed)
  end
end
