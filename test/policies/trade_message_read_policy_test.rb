require "test_helper"

class TradeMessageReadPolicyTest < ActiveSupport::TestCase
  test "a visitor may not mark a thread read" do
    assert_not TradeMessageReadPolicy.new(nil, :trade_message_read).create?
  end

  [ :player, :moderator, :administrator ].each do |role|
    test "a #{role} may" do
      assert TradeMessageReadPolicy.new(accounts_players(role), :trade_message_read).create?
    end
  end
end
