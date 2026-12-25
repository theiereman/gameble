require "test_helper"
require "support/game_packs"
require_relative "support/mission_records"

# Two collections of one mission's capsule by the same player at the same instant: the bank lock serialises them.
# Each thread has its own connection, so the test commits for real and cleans up after itself.
class Game::CollectMissionCapsuleConcurrencyTest < ActiveSupport::TestCase
  include GamePacks
  include MissionRecords

  self.use_transactional_tests = false

  setup do
    @player = accounts_players(:player)
  end

  teardown do
    Game::MissionCompletion.where(player_id: @player.id).delete_all
    Game::Pack.where(player_id: @player.id).delete_all
    Game::Fortune.where(player_id: @player.id).delete_all
    stream = Game::Operation.stream_name(@player.id)
    connection = ActiveRecord::Base.connection
    event_ids = connection.select_values(ActiveRecord::Base.sanitize_sql_array([ "SELECT event_id FROM event_store_events_in_streams WHERE stream = ?", stream ]))
    connection.exec_delete(ActiveRecord::Base.sanitize_sql_array([ "DELETE FROM event_store_events_in_streams WHERE stream = ?", stream ]))
    connection.exec_delete(ActiveRecord::Base.sanitize_sql_array([ "DELETE FROM event_store_events WHERE event_id IN (?)", event_ids ])) if event_ids.any?
  end

  %w[capsules weekly_capsules].each do |mission|
    test "two collections of #{mission} at once: one succeeds, the other is refused; one record, one capsule" do
      day = mission_day(mission, from: Time.current.utc.to_date)
      travel_to(day.in_time_zone("UTC") + 12.hours)
      day = day.beginning_of_week(:monday) if mission == "weekly_capsules"
      mission_completion!(@player, mission, day:)
      gate = Queue.new
      threads = Array.new(2) do
        Thread.new do
          ActiveRecord::Base.connection_pool.with_connection do
            gate.pop
            Game::Missions::CollectCapsule.new.call(player: Accounts::PlayerById.call(@player.id), mission:, period_start: day)
          end
        end
      end
      2.times { gate << :go }
      results = threads.map(&:value)

      assert_equal 1, results.count(&:success?)
      assert_equal [ :mission_already_collected ], results.select(&:failure?).map(&:failure)
      assert_equal 1, mission_completion_count(@player)
      assert_equal 1, mission_pack_count(@player)
    end
  end
end
