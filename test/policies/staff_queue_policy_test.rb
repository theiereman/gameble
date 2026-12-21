require "test_helper"

class StaffQueuePolicyTest < ActiveSupport::TestCase
  def player_for(role) = role == :visitor ? nil : accounts_players(role)

  { visitor: false, player: false, moderator: true, administrator: true }.each do |role, allowed|
    test "the queue's list is #{allowed ? "open to" : "closed to"} a #{role}" do
      assert_equal allowed, StaffQueuePolicy.new(player_for(role), :staff_queue).show?
    end

    test "a name is #{allowed ? "decided by" : "refused to"} a #{role}" do
      policy = StaffQueueNamePolicy.new(player_for(role), :staff_queue_name)

      assert_equal [ allowed, allowed ], [ policy.keep?, policy.decline? ]
    end

    test "a tie is #{allowed ? "decided by" : "refused to"} a #{role}" do
      policy = StaffQueueTiePolicy.new(player_for(role), :staff_queue_tie)

      assert_equal [ allowed, allowed ], [ policy.linked?, policy.unlinked? ]
    end
  end

  test "a banned moderator is refused the list and the decisions" do
    banned = accounts_players(:moderator)
    banned.update_columns(banned_at: Time.current)
    policy = StaffQueueNamePolicy.new(banned, :staff_queue_name)

    assert_not StaffQueuePolicy.new(banned, :staff_queue).show?
    assert_equal [ false, false ], [ policy.keep?, policy.decline? ]
  end

  test "the policies and the staff accounts query agree" do
    accounts_players(:moderator).update_columns(banned_at: Time.current)
    everyone = [ :player, :moderator, :administrator ].map { accounts_players(it) }

    assert_equal Accounts::StaffPlayers.call.to_a.sort_by(&:id), everyone.select { StaffQueuePolicy.new(it, :staff_queue).show? }.sort_by(&:id)
  end
end
