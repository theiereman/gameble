require "test_helper"

class Accounts::AnnouncementSpendGuardTest < ActiveSupport::TestCase
  test "the limit is five drafts a day unless the setting says otherwise" do
    assert_equal 5, Accounts::AnnouncementSpendGuard.daily_limit(nil)
    assert_equal 5, Accounts::AnnouncementSpendGuard.daily_limit("")
    assert_equal 5, Accounts::AnnouncementSpendGuard.daily_limit("many")
    assert_equal 12, Accounts::AnnouncementSpendGuard.daily_limit(" 12 ")
  end

  test "zero, a negative number and off switch generation off" do
    assert_equal 0, Accounts::AnnouncementSpendGuard.daily_limit("0")
    assert_equal 0, Accounts::AnnouncementSpendGuard.daily_limit("-3")
    assert_equal 0, Accounts::AnnouncementSpendGuard.daily_limit("OFF")
  end
end
