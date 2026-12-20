require "test_helper"
require_relative "../support/squad_wars"

class Game::Squads::WarRosterTest < ActiveSupport::TestCase
  include SquadWars

  setup { build_war }

  test "a war's roster is every player seated on either side, and nobody for an unknown war" do
    roster = Game::Squads::WarRoster.player_ids(@war.token)

    assert_equal (@ours + @theirs).map(&:id).sort, roster.sort
    assert_empty Game::Squads::WarRoster.player_ids("unknown")
  end
end
