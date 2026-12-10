require "test_helper"

class Accounts::PlayerReadersTest < ActiveSupport::TestCase
  test "the directory lists the players with the scopes of their model" do
    assert_not_empty Accounts::PlayerDirectory.call.in_good_standing.to_a
  end

  test "the players of the directory are read only and no write goes through it" do
    assert Accounts::PlayerDirectory.call.first.readonly?
    assert_raises(ActiveRecord::ReadOnlyRecord) { Accounts::PlayerDirectory.call.where(id: 0).update_all(role: "administrator") }
    assert_raises(ActiveRecord::ReadOnlyRecord) { Accounts::PlayerDirectory.call.delete_all }
  end

  test "player_kind recognises a player and nothing else" do
    assert Accounts::PlayerKind.player?(Accounts::PlayerDirectory.call.first)
    assert_not Accounts::PlayerKind.player?(nil)
    assert_not Accounts::PlayerKind.player?("a player")
  end

  test "acting staff is a persisted staff player not removed" do
    assert_not Accounts::ActingStaff.call(nil)
    assert_not Accounts::ActingStaff.call(Accounts::PlayerDirectory.call.where(role: "player").first)
  end
end
