require "test_helper"

class PersonalMessageSeenPolicyTest < ActiveSupport::TestCase
  test "a visitor may not mark a personal message seen" do
    assert_not PersonalMessageSeenPolicy.new(nil, :personal_message_seen).create?
  end

  [ :player, :moderator, :administrator ].each do |role|
    test "a #{role} may" do
      assert PersonalMessageSeenPolicy.new(accounts_players(role), :personal_message_seen).create?
    end
  end
end
