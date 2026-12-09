require "test_helper"

class Accounts::RelationsTest < ActiveSupport::TestCase
  test "players lists the players with the scopes of their model" do
    assert_equal Accounts::Player.count, Accounts::Relations.players.count
    assert_equal Accounts::Player.in_good_standing.to_sql, Accounts::Relations.players.in_good_standing.to_sql
  end

  test "player? recognises a player and nothing else" do
    assert Accounts::Relations.player?(Accounts::Player.first)
    assert_not Accounts::Relations.player?(nil)
    assert_not Accounts::Relations.player?("a player")
  end
end
