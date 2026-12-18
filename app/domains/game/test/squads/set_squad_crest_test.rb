require "test_helper"
require "support/game_packs"
require "support/squad_fixtures"

class Game::Squads::SetSquadCrestTest < ActiveSupport::TestCase
  include GamePacks
  include SquadFixtures

  CHOICE = { shape: "banner", pattern: "chevron", color_1: "violet", color_2: "gold", icon: "eagle", icon_color: "lime" }.freeze

  setup do
    @world = build_squad_world
    @leader = @world.public_members.first
  end

  def set_crest(crest = CHOICE, player: @leader) = Game::Squads::SetSquadCrest.new.call(player:, crest:)

  def crest_columns = @world.public_squad.reload.slice(:crest_shape, :crest_pattern, :crest_color_1, :crest_color_2, :crest_icon, :crest_icon_color).symbolize_keys

  test "the leader sets the crest and it is published with the squad token, the five pieces and the members" do
    assert set_crest.success?

    assert_equal({ crest_shape: "banner", crest_pattern: "chevron", crest_color_1: "violet", crest_color_2: "gold", crest_icon: "eagle", crest_icon_color: "lime" }, crest_columns)
    event = game_events(@leader, Game::SquadCrestSet).sole
    assert_equal({ squad_token: @world.public_squad.token, **CHOICE, player_ids: @world.public_members.map(&:id) }, event.data)
  end

  test "a piece outside its list is refused and nothing changes" do
    before = crest_columns

    { shape: "potato", pattern: "plaid", color_1: "pink", color_2: nil, icon: "skull", icon_color: "pink" }.each do |field, value|
      assert_equal :invalid_squad_crest, set_crest(CHOICE.merge(field => value)).failure, "#{field} #{value.inspect} should be refused"
    end
    assert_equal :invalid_squad_crest, set_crest(CHOICE.except(:icon)).failure
    assert_equal before, crest_columns
    assert_empty game_events(@leader, Game::SquadCrestSet)
  end

  test "a member who is not the leader and a player in no squad are refused" do
    before = crest_columns

    assert_equal :not_leader, set_crest(player: @world.public_members.second).failure
    assert_equal :not_in_squad, set_crest(player: accounts_players(:player)).failure
    assert_equal before, crest_columns
  end
end
