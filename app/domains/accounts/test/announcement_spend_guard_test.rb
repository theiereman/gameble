require "test_helper"
require "support/singleton_stub"

class Accounts::AnnouncementSpendGuardTest < ActiveSupport::TestCase
  include SingletonStub

  test "the limit is five drafts a day unless the setting says otherwise" do
    assert_equal 5, Accounts::AnnouncementSpendGuard.daily_limit(nil)
    assert_equal 5, Accounts::AnnouncementSpendGuard.daily_limit("")
    assert_equal 12, Accounts::AnnouncementSpendGuard.daily_limit(" 12 ")
  end

  test "a setting that is not a whole number switches generation off and logs one warning" do
    lines = []
    logger = Object.new.tap { |fake| fake.define_singleton_method(:warn) { |line| lines << line } }

    %w[5.5 of many].each do |setting|
      assert_equal 0, stub_singleton(Rails, :logger, -> { logger }) { Accounts::AnnouncementSpendGuard.daily_limit(setting) }
    end

    assert_equal 3, lines.size
  end

  test "zero, a negative number and off switch generation off" do
    assert_equal 0, Accounts::AnnouncementSpendGuard.daily_limit("0")
    assert_equal 0, Accounts::AnnouncementSpendGuard.daily_limit("-3")
    assert_equal 0, Accounts::AnnouncementSpendGuard.daily_limit("OFF")
  end
end
