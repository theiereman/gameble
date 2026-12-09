require "test_helper"

class Accounts::RelationsTest < ActiveSupport::TestCase
  test "players lists the players with the scopes of their model" do
    assert_not_empty Accounts::Relations.players.in_good_standing.to_a
  end

  test "player? recognises a player and nothing else" do
    assert Accounts::Relations.player?(Accounts::Relations.players.first)
    assert_not Accounts::Relations.player?(nil)
    assert_not Accounts::Relations.player?("a player")
  end
end
