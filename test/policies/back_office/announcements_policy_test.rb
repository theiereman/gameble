require "test_helper"

class BackOffice::AnnouncementsPolicyTest < ActiveSupport::TestCase
  ROLES = %i[visitor player moderator administrator].freeze

  def player_as(role) = role == :visitor ? nil : accounts_players(role)

  test "index? is allowed to administrator and denied to the others" do
    allowed = %i[administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), BackOffice::AnnouncementsPolicy.new(player_as(role), :announcements).index?, "index? for #{role}"
    end
  end

  test "create? is allowed to administrator and denied to the others" do
    allowed = %i[administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), BackOffice::AnnouncementsPolicy.new(player_as(role), :announcements).create?, "create? for #{role}"
    end
  end

  test "update? is allowed to administrator and denied to the others" do
    allowed = %i[administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), BackOffice::AnnouncementsPolicy.new(player_as(role), :announcements).update?, "update? for #{role}"
    end
  end

  test "publish? is allowed to administrator and denied to the others" do
    allowed = %i[administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), BackOffice::AnnouncementsPolicy.new(player_as(role), :announcements).publish?, "publish? for #{role}"
    end
  end

  test "withdraw? is allowed to administrator and denied to the others" do
    allowed = %i[administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), BackOffice::AnnouncementsPolicy.new(player_as(role), :announcements).withdraw?, "withdraw? for #{role}"
    end
  end
end
