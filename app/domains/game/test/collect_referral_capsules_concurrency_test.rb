require "test_helper"
require "support/game_packs"
require_relative "support/referral_records"

class Game::CollectReferralCapsulesConcurrencyTest < ActiveSupport::TestCase
  include GamePacks
  include ReferralRecords

  self.use_transactional_tests = false

  setup { @player = accounts_players(:player) }

  teardown do
    delete_referrals!(@player)
    Game::Pack.where(player_id: @player.id).delete_all
    stream = Game::Operation.stream_name(@player.id)
    connection = ActiveRecord::Base.connection
    event_ids = connection.select_values(ActiveRecord::Base.sanitize_sql_array([ "SELECT event_id FROM event_store_events_in_streams WHERE stream = ?", stream ]))
    connection.exec_delete(ActiveRecord::Base.sanitize_sql_array([ "DELETE FROM event_store_events_in_streams WHERE stream = ?", stream ]))
    connection.exec_delete(ActiveRecord::Base.sanitize_sql_array([ "DELETE FROM event_store_events WHERE event_id IN (?)", event_ids ])) if event_ids.any?
  end

  test "two collections at once give each waiting capsule once; the other press is refused" do
    2.times { waiting_referral!(@player) }
    gate = Queue.new
    threads = Array.new(2) do
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          gate.pop
          Game::CollectReferralCapsules.new.call(player: Accounts::PlayerById.call(@player.id))
        end
      end
    end
    2.times { gate << :go }

    results = threads.map(&:value)

    assert_equal [ :referral_none_waiting ], results.select(&:failure?).map(&:failure)
    assert_equal 2, pack_count(@player)
  end
end
