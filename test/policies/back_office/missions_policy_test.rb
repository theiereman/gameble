require "test_helper"

module BackOffice
  class MissionsPolicyTest < ActiveSupport::TestCase
    def policy_for(role) = MissionsPolicy.new(role == :visitor ? nil : accounts_players(role), :missions)

    { visitor: false, player: false, moderator: true, administrator: true }.each do |role, allowed|
      test "a #{role} #{allowed ? "reads" : "may not read"} the missions' figures" do
        assert_equal allowed, policy_for(role).show? || false
      end
    end
  end
end
