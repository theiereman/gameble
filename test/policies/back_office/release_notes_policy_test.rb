require "test_helper"

class BackOffice::ReleaseNotesPolicyTest < ActiveSupport::TestCase
  ROLES = %i[visitor player moderator administrator].freeze

  def player_as(role) = role == :visitor ? nil : accounts_players(role)

  test "index? is allowed to administrator and denied to the others" do
    allowed = %i[administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), BackOffice::ReleaseNotesPolicy.new(player_as(role), :release_notes).index?, "index? for #{role}"
    end
  end

  test "create? is allowed to administrator and denied to the others" do
    allowed = %i[administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), BackOffice::ReleaseNotesPolicy.new(player_as(role), :release_notes).create?, "create? for #{role}"
    end
  end

  test "edit? is allowed to administrator and denied to the others" do
    allowed = %i[administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), BackOffice::ReleaseNotesPolicy.new(player_as(role), :release_notes).edit?, "edit? for #{role}"
    end
  end

  test "save? is allowed to administrator and denied to the others" do
    allowed = %i[administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), BackOffice::ReleaseNotesPolicy.new(player_as(role), :release_notes).save?, "save? for #{role}"
    end
  end

  test "preview? is allowed to administrator and denied to the others" do
    allowed = %i[administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), BackOffice::ReleaseNotesPolicy.new(player_as(role), :release_notes).preview?, "preview? for #{role}"
    end
  end

  test "state? is allowed to administrator and denied to the others" do
    allowed = %i[administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), BackOffice::ReleaseNotesPolicy.new(player_as(role), :release_notes).state?, "state? for #{role}"
    end
  end

  test "translate? is allowed to administrator and denied to the others" do
    allowed = %i[administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), BackOffice::ReleaseNotesPolicy.new(player_as(role), :release_notes).translate?, "translate? for #{role}"
    end
  end

  test "condense? is allowed to administrator and denied to the others" do
    allowed = %i[administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), BackOffice::ReleaseNotesPolicy.new(player_as(role), :release_notes).condense?, "condense? for #{role}"
    end
  end
end
